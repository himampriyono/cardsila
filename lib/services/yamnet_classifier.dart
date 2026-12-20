// import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';

class YamnetPrediction {
  final String label;
  final double score;

  const YamnetPrediction({required this.label, required this.score});
}

class YamnetClassifier {
  Interpreter? _interpreter;

  late final List<String> _labels;

  static const int inputSamples = 15600;

  static const int classCount = 521;

  List<String> get labels => _labels;

  Future<void> load() async {
    final modelData = await rootBundle.load('assets/models/yamnet.tflite');

    _interpreter = Interpreter.fromBuffer(modelData.buffer.asUint8List());

    final labelsText = await rootBundle.loadString(
      'assets/models/yamnet_label_list.txt',
    );

    _labels = _parseLabels(labelsText);

    if (_labels.length != classCount) {
      throw Exception(
        'Expected $classCount YAMNet labels, '
        'got ${_labels.length}.',
      );
    }

    final inputTensor = _interpreter!.getInputTensor(0);

    final outputTensor = _interpreter!.getOutputTensor(0);

    debugPrint('[YAMNET] initialized');

    debugPrint('[YAMNET] input=${inputTensor.shape}');

    debugPrint('[YAMNET] inputType=${inputTensor.type}');

    debugPrint('[YAMNET] output=${outputTensor.shape}');

    debugPrint('[YAMNET] outputType=${outputTensor.type}');
  }

  List<String> _parseLabels(String text) {
    final lines = text
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      throw Exception('YAMNet label file kosong.');
    }

    // Format:
    //
    // index,mid,display_name
    //
    // 0,/m/09x0r,Speech
    //
    final result = <String>[];

    for (int i = 1; i < lines.length; i++) {
      final line = lines[i];

      final firstComma = line.indexOf(',');

      final secondComma = line.indexOf(',', firstComma + 1);

      if (firstComma < 0 || secondComma < 0) {
        continue;
      }

      final label = line.substring(secondComma + 1);

      result.add(_removeQuotes(label));
    }

    return result;
  }

  String _removeQuotes(String value) {
    final trimmed = value.trim();

    if (trimmed.length >= 2 &&
        trimmed.startsWith('"') &&
        trimmed.endsWith('"')) {
      return trimmed.substring(1, trimmed.length - 1);
    }

    return trimmed;
  }

  List<YamnetPrediction> predict(Float32List samples) {
    if (_interpreter == null) {
      throw StateError('YAMNet belum di-load.');
    }

    if (samples.length != inputSamples) {
      throw ArgumentError(
        'YAMNet expected '
        '$inputSamples samples, '
        'got ${samples.length}.',
      );
    }

    final input = samples;

    final output = <List<double>>[List<double>.filled(classCount, 0.0)];

    _interpreter!.run(input, output);

    final scores = output[0];

    final predictions = <YamnetPrediction>[];

    for (int i = 0; i < scores.length; i++) {
      predictions.add(YamnetPrediction(label: _labels[i], score: scores[i]));
    }

    predictions.sort((a, b) => b.score.compareTo(a.score));

    return predictions;
  }

  void dispose() {
    _interpreter?.close();

    _interpreter = null;
  }
}
