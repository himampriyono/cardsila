import 'dart:convert';
import 'dart:io';

import '../models/sibi_device.dart';
import '../models/sibi_prediction.dart';

class SibiPredictionService {
  bool _sending = false;

  String? _lastSentLabel;

  double _lastSentConfidence = 0.0;

  bool get isSending => _sending;

  String? get lastSentLabel => _lastSentLabel;

  double get lastSentConfidence => _lastSentConfidence;

  Future<bool> send({
    required SibiDevice device,
    required SibiPrediction prediction,
  }) async {
    if (_sending) {
      return false;
    }

    if (_lastSentLabel == prediction.label) {
      return false;
    }

    _sending = true;

    HttpClient? client;

    try {
      client = HttpClient();

      client.connectionTimeout = const Duration(seconds: 2);

      client.idleTimeout = const Duration(seconds: 2);

      final uri = Uri.parse(device.predictionUrl);

      print('[SIBI] Sending prediction to: $uri');

      final request = await client.postUrl(uri);

      final body = jsonEncode({
        'label': prediction.label,
        'confidence': prediction.confidence,
      });

      final bodyBytes = utf8.encode(body);

      request.headers.contentType = ContentType.json;

      request.headers.contentLength = bodyBytes.length;

      request.add(bodyBytes);

      print('[SIBI] Prediction body: $body');

      final response = await request.close().timeout(
        const Duration(seconds: 2),
      );

      final responseBody = await response.transform(utf8.decoder).join();

      print(
        '[SIBI] Prediction response: '
        '${response.statusCode} '
        '$responseBody',
      );

      if (response.statusCode != 200) {
        return false;
      }

      _lastSentLabel = prediction.label;

      _lastSentConfidence = prediction.confidence;

      print(
        '[SIBI] Prediction sent: '
        '${prediction.label} '
        '${(prediction.confidence * 100).toStringAsFixed(2)}%',
      );

      return true;
    } catch (e, stack) {
      print('[SIBI] Prediction send error: $e');

      print(stack);

      return false;
    } finally {
      client?.close(force: true);

      _sending = false;
    }
  }

  void reset() {
    _lastSentLabel = null;
    _lastSentConfidence = 0.0;
  }

  void dispose() {
    _sending = false;
  }
}
