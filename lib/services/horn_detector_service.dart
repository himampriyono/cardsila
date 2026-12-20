import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'yamnet_classifier.dart';

class HornScore {
  final String label;
  final double score;

  const HornScore({required this.label, required this.score});
}

class HornDetectionResult {
  final String bestLabel;
  final double bestScore;
  final List<HornScore> categories;
  final List<YamnetPrediction> top5;
  final DateTime timestamp;

  const HornDetectionResult({
    required this.bestLabel,
    required this.bestScore,
    required this.categories,
    required this.top5,
    required this.timestamp,
  });
}

class HornDetectorService {
  // Sesuai MainActivity.kt saat ini.
  static const MethodChannel _controlChannel = MethodChannel('sibi/horn_audio');

  static const EventChannel _audioChannel = EventChannel(
    'sibi/horn_audio/events',
  );

  static const double defaultThreshold = 0.125;
  static const int defaultRequiredHits = 1;
  static const Duration defaultCooldown = Duration(milliseconds: 500);

  static const int _windowSize = 15600;
  static const int _hopSize = 8000;

  // Kelas YAMNet yang relevan dengan klakson.
  static const List<String> hornLabels = [
    'Honk',
    'Vehicle horn, car horn, honking',
    'Toot',
    'Air horn, truck horn',
    'Train horn',
    'Foghorn',
    'Car alarm',
    'Buzzer',
    'Beep, bleep',
  ];

  final YamnetClassifier _yamnet = YamnetClassifier();

  StreamSubscription<dynamic>? _audioSubscription;

  final StreamController<HornDetectionResult> _results =
      StreamController<HornDetectionResult>.broadcast();

  final StreamController<HornDetectionResult> _confirmed =
      StreamController<HornDetectionResult>.broadcast();

  final List<double> _audioBuffer = [];

  double _threshold = defaultThreshold;
  int _requiredHits = defaultRequiredHits;
  Duration _cooldown = defaultCooldown;

  int _hitCount = 0;
  int? _pendingByte;

  bool _armed = true;
  bool _running = false;
  bool _processing = false;

  DateTime? _cooldownUntil;
  HornDetectionResult? _lastResult;

  double get threshold => _threshold;
  int get requiredHits => _requiredHits;
  Duration get cooldown => _cooldown;
  bool get isRunning => _running;

  HornDetectionResult? get lastResult => _lastResult;

  Stream<HornDetectionResult> get results => _results.stream;

  Stream<HornDetectionResult> get confirmedEvents => _confirmed.stream;

  Future<void> start() async {
    if (_running) return;

    await _yamnet.load();

    debugPrint('[YAMNET] Horn-related labels: $hornLabels');

    _audioBuffer.clear();
    _pendingByte = null;

    _hitCount = 0;
    _armed = true;
    _cooldownUntil = null;

    // Subscribe sebelum native AudioRecord dimulai.
    _audioSubscription = _audioChannel.receiveBroadcastStream().listen(
      _handleAudio,
      onError: (Object error, StackTrace stackTrace) {
        _running = false;

        debugPrint('[HORN AUDIO] Stream error: $error');
      },
    );

    try {
      _running = true;

      await _controlChannel.invokeMethod<bool>('start');

      debugPrint('[HORN] Detector started');

      for (final label in hornLabels) {
        if (_yamnet.labels.contains(label)) {
          debugPrint('[HORN] Target class available: $label');
        } else {
          debugPrint('[HORN] Target class not found: $label');
        }
      }
    } catch (e) {
      _running = false;

      await _audioSubscription?.cancel();
      _audioSubscription = null;

      debugPrint('[HORN] Start failed: $e');

      rethrow;
    }
  }

  void _handleAudio(dynamic event) {
    if (!_running || event is! List) return;

    int i = 0;

    // Menyelesaikan sampel yang terpotong di chunk sebelumnya.
    if (_pendingByte != null && event.isNotEmpty) {
      final low = _pendingByte!;
      final high = (event[0] as num).toInt() & 0xFF;

      _addSample(low | (high << 8));

      _pendingByte = null;
      i = 1;
    }

    // PCM signed 16-bit little-endian.
    for (; i + 1 < event.length; i += 2) {
      final low = (event[i] as num).toInt() & 0xFF;
      final high = (event[i + 1] as num).toInt() & 0xFF;

      _addSample(low | (high << 8));
    }

    // Simpan byte terakhir jika chunk berjumlah ganjil.
    if (i < event.length) {
      _pendingByte = (event[i] as num).toInt() & 0xFF;
    }

    _processAvailableWindows();
  }

  void _addSample(int rawSample) {
    int sample = rawSample;

    if (sample >= 32768) {
      sample -= 65536;
    }

    _audioBuffer.add(sample / 32768.0);
  }

  void _processAvailableWindows() {
    while (_running && !_processing && _audioBuffer.length >= _windowSize) {
      final samples = Float32List.fromList(
        _audioBuffer.sublist(0, _windowSize),
      );

      // Sliding window dengan overlap.
      _audioBuffer.removeRange(0, _hopSize);

      _runInference(samples);
    }
  }

  void _runInference(Float32List samples) {
    if (_processing || !_running) return;

    _processing = true;

    try {
      final predictions = _yamnet.predict(samples);

      final categories = <HornScore>[];

      double bestScore = 0.0;
      String bestLabel = '';

      for (final prediction in predictions) {
        if (!hornLabels.contains(prediction.label)) {
          continue;
        }

        categories.add(
          HornScore(label: prediction.label, score: prediction.score),
        );

        if (prediction.score > bestScore) {
          bestScore = prediction.score;
          bestLabel = prediction.label;
        }
      }

      final result = HornDetectionResult(
        bestLabel: bestLabel,
        bestScore: bestScore,
        categories: categories,
        top5: predictions.take(5).toList(),
        timestamp: DateTime.now(),
      );

      _lastResult = result;
      _results.add(result);

      _processEvent(result);

      debugPrint(
        '[YAMNET] Best: '
        '${result.top5.isNotEmpty ? result.top5.first.label : "Unknown"} '
        '${result.top5.isNotEmpty ? result.top5.first.score.toStringAsFixed(4) : "0"} '
        '| Horn: $bestLabel '
        '${bestScore.toStringAsFixed(4)}',
      );
    } catch (e, stackTrace) {
      debugPrint('[HORN] Inference error: $e');
      debugPrint('$stackTrace');
    } finally {
      _processing = false;
    }
  }

  void _processEvent(HornDetectionResult result) {
    final now = DateTime.now();

    if (!_armed) {
      if (_cooldownUntil != null && !now.isBefore(_cooldownUntil!)) {
        _armed = true;
        _cooldownUntil = null;
        _hitCount = 0;
      }
    }

    if (!_armed) return;

    // Tidak ada kelas klakson yang ditemukan.
    if (result.bestLabel.isEmpty || result.bestScore < _threshold) {
      _hitCount = 0;
      return;
    }

    _hitCount++;

    if (_hitCount < _requiredHits) return;

    _hitCount = 0;
    _armed = false;
    _cooldownUntil = now.add(_cooldown);

    debugPrint(
      '[HORN CONFIRMED] '
      '${result.bestLabel} '
      '${result.bestScore.toStringAsFixed(4)}',
    );

    _confirmed.add(result);
  }

  void setThreshold(double value) {
    _threshold = value.clamp(0.0, 1.0);
    _hitCount = 0;
  }

  void setRequiredHits(int value) {
    _requiredHits = value.clamp(1, 5);
    _hitCount = 0;
  }

  void setCooldown(Duration value) {
    _cooldown = value;
  }

  Future<void> stop() async {
    if (!_running) return;

    _running = false;

    // Hentikan listener sebelum menghentikan AudioRecord.
    await _audioSubscription?.cancel();
    _audioSubscription = null;

    try {
      await _controlChannel.invokeMethod<bool>('stop');
    } catch (e) {
      debugPrint('[HORN] Stop error: $e');
    }

    _audioBuffer.clear();
    _pendingByte = null;

    _processing = false;
    _hitCount = 0;
    _armed = true;
    _cooldownUntil = null;

    debugPrint('[HORN] Detector stopped');
  }

  Future<void> dispose() async {
    await stop();

    _yamnet.dispose();

    await _results.close();
    await _confirmed.close();
  }
}
