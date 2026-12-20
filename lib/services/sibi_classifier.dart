import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';

import '../models/sibi_prediction.dart';

class SibiClassifier {
  Interpreter? _interpreter;

  late final List<String> _classes;
  late final List<double> _mean;
  late final List<double> _scale;

  Future<void> load() async {
    final modelData = await rootBundle.load(
      'assets/models/sibi_classifier_float32.tflite',
    );

    _interpreter = Interpreter.fromBuffer(modelData.buffer.asUint8List());

    final scalerText = await rootBundle.loadString(
      'assets/models/feature_scaler.json',
    );

    final scalerJson = jsonDecode(scalerText);

    _mean = List<double>.from(
      scalerJson['mean'].map((value) => (value as num).toDouble()),
    );

    _scale = List<double>.from(
      scalerJson['scale'].map((value) => (value as num).toDouble()),
    );

    final classesText = await rootBundle.loadString(
      'assets/models/classes_sibi.json',
    );

    final classesJson = jsonDecode(classesText);

    _classes = List<String>.from(classesJson['classes']);

    if (_mean.length != 63) {
      throw Exception(
        'Expected 63 scaler values, '
        'got ${_mean.length}.',
      );
    }

    if (_scale.length != 63) {
      throw Exception(
        'Expected 63 scale values, '
        'got ${_scale.length}.',
      );
    }

    if (_classes.length != 60) {
      throw Exception(
        'Expected 60 classes, '
        'got ${_classes.length}.',
      );
    }

    final inputTensor = _interpreter!.getInputTensor(0);

    final outputTensor = _interpreter!.getOutputTensor(0);

    print('SIBI TFLite initialized');

    print(
      'Input shape: '
      '${inputTensor.shape}',
    );

    print(
      'Input type: '
      '${inputTensor.type}',
    );

    print(
      'Output shape: '
      '${outputTensor.shape}',
    );
  }

  SibiPrediction predict(List<double> rawFeatures) {
    if (_interpreter == null) {
      throw StateError('Classifier not loaded.');
    }

    if (rawFeatures.length != 63) {
      throw ArgumentError(
        'Expected 63 features, '
        'got ${rawFeatures.length}.',
      );
    }

    final scaledFeatures = List<double>.generate(63, (index) {
      final scale = _scale[index];

      if (scale.abs() < 1e-12) {
        return 0.0;
      }

      return (rawFeatures[index] - _mean[index]) / scale;
    });

    final input = <List<double>>[scaledFeatures];

    final output = List.generate(1, (_) => List<double>.filled(60, 0.0));

    _interpreter!.run(input, output);

    final logits = output[0];

    double maxLogit = logits[0];

    for (final value in logits) {
      if (value > maxLogit) {
        maxLogit = value;
      }
    }

    final probabilities = List<double>.generate(logits.length, (index) {
      return math.exp(logits[index] - maxLogit) /
          logits
              .map((value) => math.exp(value - maxLogit))
              .reduce((a, b) => a + b);
    });

    final indices = List<int>.generate(probabilities.length, (index) => index);

    indices.sort((a, b) => probabilities[b].compareTo(probabilities[a]));

    final best = indices.first;

    final top3 = indices
        .take(3)
        .map((index) => MapEntry(_classes[index], probabilities[index]))
        .toList();

    return SibiPrediction(
      label: _classes[best],

      confidence: probabilities[best],

      top3: top3,
    );
  }

  void dispose() {
    _interpreter?.close();

    _interpreter = null;
  }
}
