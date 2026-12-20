import 'package:flutter/material.dart';

import '../services/mediapipe_bridge.dart';

class LandmarkPainter extends CustomPainter {
  final List<NativeHand> hands;
  final Size sourceSize;

  const LandmarkPainter({required this.hands, required this.sourceSize});

  static const List<List<int>> connections = [
    [0, 1],
    [1, 2],
    [2, 3],
    [3, 4],
    [0, 5],
    [5, 6],
    [6, 7],
    [7, 8],
    [0, 9],
    [9, 10],
    [10, 11],
    [11, 12],
    [0, 13],
    [13, 14],
    [14, 15],
    [15, 16],
    [0, 17],
    [17, 18],
    [18, 19],
    [19, 20],
    [5, 9],
    [9, 13],
    [13, 17],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (sourceSize.isEmpty || size.isEmpty) return;

    // Image.memory uses BoxFit.contain and centered alignment.
    // Apply the same fit calculation to the landmark canvas.
    final fitted = applyBoxFit(BoxFit.contain, sourceSize, size);
    final imageRect = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & size,
    );

    final pointPaint = Paint()
      ..color = Colors.purple
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final linePaint = Paint()
      ..color = Colors.blueAccent
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    for (final hand in hands) {
      final landmarks = hand.landmarks;
      if (landmarks.length != 21) continue;

      final points = landmarks
          .map((landmark) {
            return Offset(
              imageRect.left + landmark.x * imageRect.width,
              imageRect.top + landmark.y * imageRect.height,
            );
          })
          .toList(growable: false);

      for (final connection in connections) {
        canvas.drawLine(
          points[connection[0]],
          points[connection[1]],
          linePaint,
        );
      }

      for (final point in points) {
        canvas.drawCircle(point, 4, pointPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant LandmarkPainter oldDelegate) {
    return oldDelegate.hands != hands || oldDelegate.sourceSize != sourceSize;
  }
}
