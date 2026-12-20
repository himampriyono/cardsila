import 'package:flutter/material.dart';

class PerformancePanel extends StatelessWidget {
  final int streamFps;
  final int inferenceFps;

  const PerformancePanel({
    super.key,
    required this.streamFps,
    required this.inferenceFps,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(190),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('Stream: $streamFps FPS'),
          Text('Inference: $inferenceFps FPS'),
        ],
      ),
    );
  }
}
