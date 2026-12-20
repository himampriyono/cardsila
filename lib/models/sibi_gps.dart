class SibiGps {
  final String deviceId;
  final String source;
  final bool valid;
  final double latitude;
  final double longitude;
  final double altitude;
  final double speed;
  final int satellites;

  const SibiGps({
    required this.deviceId,
    this.source = 'esp32',
    required this.valid,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.speed,
    required this.satellites,
  });

  factory SibiGps.fromJson(Map<String, dynamic> json) {
    return SibiGps(
      deviceId: json['device_id']?.toString() ?? '',
      source: json['source']?.toString() ?? 'esp32',
      valid: json['valid'] == true,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      altitude: (json['altitude'] as num?)?.toDouble() ?? 0.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 0.0,
      satellites: (json['satellites'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  String toString() {
    return 'SibiGps('
        'source=$source, '
        'valid=$valid, '
        'lat=$latitude, '
        'lon=$longitude, '
        'alt=$altitude, '
        'speed=$speed, '
        'sat=$satellites'
        ')';
  }
}
