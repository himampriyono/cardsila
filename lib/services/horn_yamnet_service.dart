import 'package:flutter/foundation.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'dart:typed_data';

class HornYamnetService {
  static const String modelPath = 'assets/models/yamnet.tflite';

  Interpreter? _interpreter;

  bool get isInitialized => _interpreter != null;

  List<String> _labels = [];

  List<String> get labels => _labels;
  static const int inputSamples = 15600;
  static const int hopSamples = 8000;

  final List<double> _audioBuffer = [];

  bool _isProcessing = false;

  Future<void> initialize() async {
    if (_interpreter != null) return;

    try {
      debugPrint('[YAMNET] Loading model...');

      final interpreter = await Interpreter.fromAsset(modelPath);

      interpreter.allocateTensors();

      _interpreter = interpreter;

      final inputs = interpreter.getInputTensors();
      final outputs = interpreter.getOutputTensors();

      debugPrint('[YAMNET] Model loaded successfully');
      debugPrint('[YAMNET] Runtime: ${Interpreter.version}');

      for (var i = 0; i < inputs.length; i++) {
        debugPrint(
          '[YAMNET] INPUT[$i] '
          'name=${inputs[i].name} '
          'shape=${inputs[i].shape} '
          'type=${inputs[i].type}',
        );
      }

      for (var i = 0; i < outputs.length; i++) {
        debugPrint(
          '[YAMNET] OUTPUT[$i] '
          'name=${outputs[i].name} '
          'shape=${outputs[i].shape} '
          'type=${outputs[i].type}',
        );
      }

      final labelData = await rootBundle.loadString(
        'assets/models/yamnet_label_list.txt',
      );

      final rows = labelData
          .split(RegExp(r'\r?\n'))
          .where((row) => row.trim().isNotEmpty)
          .toList();

      _labels = rows.skip(1).map((row) {
        final columns = row.split(',');

        if (columns.length < 3) {
          throw FormatException('Invalid YAMNet label row: $row');
        }

        return row
            .substring(row.indexOf(',', row.indexOf(',') + 1) + 1)
            .trim()
            .replaceAll(RegExp(r'^"|"$'), '');
      }).toList();

      debugPrint('[YAMNET] Labels loaded: ${_labels.length}');

      if (_labels.length != 521) {
        throw Exception('Expected 521 labels, got ${_labels.length}');
      }
    } catch (e, stackTrace) {
      debugPrint('[YAMNET] Initialization failed: $e');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  void addPcmChunk(List<int> bytes) {
    if (_interpreter == null || _isProcessing) return;

    // PCM 16-bit little-endian → Float32
    for (int i = 0; i + 1 < bytes.length; i += 2) {
      int sample = bytes[i] | (bytes[i + 1] << 8);

      if (sample >= 32768) {
        sample -= 65536;
      }

      _audioBuffer.add(sample / 32768.0);
    }

    if (_audioBuffer.length >= inputSamples) {
      _runInference();
    }
  }

  void _runInference() {
    if (_isProcessing || _interpreter == null) return;

    _isProcessing = true;

    try {
      final input = Float32List.fromList(_audioBuffer.sublist(0, inputSamples));

      _audioBuffer.removeRange(0, hopSamples);

      final output = [List<double>.filled(521, 0.0)];

      _interpreter!.run(input, output);

      final scores = output[0];

      final ranked = List.generate(
        scores.length,
        (index) => MapEntry(index, scores[index]),
      )..sort((a, b) => b.value.compareTo(a.value));

      // for (final item in ranked.take(5)) {
      //   debugPrint(
      //     '[YAMNET] ${_labels[item.key]}: '
      //     '${(item.value * 100).toStringAsFixed(2)}%',
      //   );
      // }
    } catch (e, stackTrace) {
      debugPrint('[YAMNET] Inference error: $e');
      debugPrint('$stackTrace');
    } finally {
      _isProcessing = false;
    }
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    debugPrint('[YAMNET] Model disposed');
  }
}
