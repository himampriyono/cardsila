import 'dart:math' as math;

import '../services/mediapipe_bridge.dart';

class LandmarkNormalizer {
  const LandmarkNormalizer();

  List<double> normalize(NativeHand hand) {
    final landmarks = hand.landmarks;

    if (landmarks.length != 21) {
      throw Exception(
        'Expected 21 landmarks, '
        'got ${landmarks.length}',
      );
    }

    final wrist = landmarks[0];

    final coords = <double>[];

    for (final landmark in landmarks) {
      final x = landmark.x - wrist.x;
      final y = landmark.y - wrist.y;
      final z = landmark.z - wrist.z;

      coords.add(x);
      coords.add(y);
      coords.add(z);
    }

    double maxDistance = 0.0;

    for (int i = 0; i < coords.length; i += 3) {
      final x = coords[i];
      final y = coords[i + 1];
      final z = coords[i + 2];

      final distance = math.sqrt(x * x + y * y + z * z);

      if (distance > maxDistance) {
        maxDistance = distance;
      }
    }

    if (maxDistance < 1e-8) {
      maxDistance = 1.0;
    }

    final normalized = coords.map((value) => value / maxDistance).toList();

    if (normalized.length != 63) {
      throw Exception(
        'Expected 63 features, '
        'got ${normalized.length}',
      );
    }

    return normalized;
  }
}
