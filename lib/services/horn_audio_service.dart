import 'dart:async';
import 'package:flutter/services.dart';
import 'dart:typed_data';

class HornAudioService {
  static const MethodChannel _methodChannel = MethodChannel('sibi/horn_audio');

  static const EventChannel _eventChannel = EventChannel(
    'sibi/horn_audio/events',
  );

  StreamSubscription<dynamic>? _subscription;

  final StreamController<List<int>> _audioController =
      StreamController<List<int>>.broadcast();

  Stream<List<int>> get audioStream => _audioController.stream;

  bool _isRunning = false;

  bool get isRunning => _isRunning;

  Future<void> start() async {
    if (_isRunning) return;

    // Subscribe before starting AudioRecord.
    _subscription ??= _eventChannel.receiveBroadcastStream().listen(
      (dynamic data) {
        if (data is Uint8List) {
          _audioController.add(data);
        } else if (data is List) {
          _audioController.add(List<int>.from(data));
        }
      },
      onError: (error) {
        print('[HORN] Audio stream error: $error');
      },
    );

    try {
      await _methodChannel.invokeMethod<bool>('start');
      _isRunning = true;
      print('[HORN] Audio recording started');
    } on PlatformException catch (e) {
      print('[HORN] Failed to start: ${e.message}');
      rethrow;
    }
  }

  Future<void> stop() async {
    if (!_isRunning) return;

    await _methodChannel.invokeMethod<bool>('stop');

    _isRunning = false;
    print('[HORN] Audio recording stopped');
  }

  Future<void> dispose() async {
    await stop();

    await _subscription?.cancel();
    _subscription = null;

    await _audioController.close();
  }
}
