import 'package:flutter/material.dart';

import '../models/sibi_prediction.dart';

class SibiInfoPanel extends StatelessWidget {
  static const Color _primaryGreen = Color(0xFF087A45);
  static const Color _activeGreen = Color(0xFF22C55E);
  static const Color _borderColor = Color(0xFFE0EAE3);
  static const Color _textPrimary = Color(0xFF13221B);
  static const Color _textSecondary = Color(0xFF53665B);

  final SibiPrediction? prediction;

  const SibiInfoPanel({super.key, required this.prediction});

  @override
  Widget build(BuildContext context) {
    final active = prediction != null;
    final confidencePercent = active
        ? (prediction!.confidence * 100).clamp(0, 100).round()
        : 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 84),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active ? _primaryGreen.withValues(alpha: 0.40) : _borderColor,
          width: active ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (active ? _primaryGreen : Colors.black).withValues(
              alpha: active ? 0.08 : 0.04,
            ),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: active
                  ? _primaryGreen.withValues(alpha: 0.12)
                  : const Color(0xFFF3F8F5),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              active ? Icons.sign_language_rounded : Icons.back_hand_outlined,
              color: active ? _primaryGreen : _textSecondary,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active ? 'ISYARAT TERDETEKSI' : 'SIAP MENDETEKSI',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: active ? _primaryGreen : _textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  active ? prediction!.label : 'Arahkan tangan ke kamera...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: active ? 26 : 14.5,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                    height: 1.15,
                    color: active ? _textPrimary : _textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // if (active) ...[
          //   const SizedBox(width: 10),
          //   Container(
          //     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          //     decoration: BoxDecoration(
          //       color: _activeGreen.withValues(alpha: 0.12),
          //       borderRadius: BorderRadius.circular(12),
          //       border: Border.all(color: _activeGreen.withValues(alpha: 0.35)),
          //     ),
          //     child: Text(
          //       '$confidencePercent%',
          //       style: const TextStyle(
          //         fontSize: 13,
          //         fontWeight: FontWeight.w800,
          //         color: _primaryGreen,
          //       ),
          //     ),
          //   ),
          // ],
        ],
      ),
    );
  }
}
