import 'dart:io';

class SibiDevice {
  final String deviceId;
  final InternetAddress address;
  final int apiPort;
  final int streamPort;

  const SibiDevice({
    required this.deviceId,
    required this.address,
    required this.apiPort,
    required this.streamPort,
  });

  String get apiUrl => 'http://${address.address}:$apiPort';

  // String get streamUrl => 'http://${address.address}:$streamPort/stream';
  String get streamUrl => 'udp://${address.address}:$streamPort';

  String get deviceUrl => '$apiUrl/device';

  String get predictionUrl => '$apiUrl/prediction';

  @override
  String toString() {
    return '$deviceId @ ${address.address} '
        '(API:$apiPort, STREAM:$streamPort)';
  }
}
