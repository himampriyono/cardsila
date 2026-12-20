class SibiPrediction {
  final String label;
  final double confidence;
  final List<MapEntry<String, double>> top3;

  const SibiPrediction({
    required this.label,
    required this.confidence,
    required this.top3,
  });
}
