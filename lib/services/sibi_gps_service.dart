import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/sibi_device.dart';
import '../models/sibi_gps.dart';

class SibiGpsService {
  static const Duration pollingInterval =
      Duration(seconds: 5);

  Timer? _timer;

  SibiDevice? _device;

  final StreamController<SibiGps> _gpsController =
      StreamController<SibiGps>.broadcast();

  Stream<SibiGps> get gps =>
      _gpsController.stream;

  bool _requestInProgress = false;

  void start(SibiDevice device) {
    stop();

    _device = device;

    // Ambil langsung saat start.
    _poll();

    _timer = Timer.periodic(
      pollingInterval,
      (_) => _poll(),
    );

    print(
      '[GPS] Polling started: '
      '${device.address.address}:${device.apiPort}/gps '
      'every 5 seconds',
    );
  }

  Future<void> _poll() async {
    if (_requestInProgress) {
      return;
    }

    final device = _device;

    if (device == null) {
      return;
    }

    _requestInProgress = true;

    HttpClient? client;

    try {
      client = HttpClient();

      client.connectionTimeout =
          const Duration(seconds: 3);

      final uri = Uri(
        scheme: 'http',
        host: device.address.address,
        port: device.apiPort,
        path: '/gps',
      );

      print('[GPS] GET $uri');

      final request =
          await client.getUrl(uri);

      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/json',
      );

      final response =
          await request.close();

      if (response.statusCode != 200) {
        print(
          '[GPS] HTTP error: '
          '${response.statusCode}',
        );

        return;
      }

      final body =
          await response.transform(
            utf8.decoder,
          ).join();

      final decoded =
          jsonDecode(body);

      if (decoded is! Map<String, dynamic>) {
        print(
          '[GPS] Invalid response.',
        );

        return;
      }

      final gps =
          SibiGps.fromJson(decoded);

      print(
        '[GPS] '
        'valid=${gps.valid} '
        'lat=${gps.latitude} '
        'lon=${gps.longitude} '
        'alt=${gps.altitude} '
        'speed=${gps.speed} '
        'sat=${gps.satellites}',
      );

      if (!_gpsController.isClosed) {
        _gpsController.add(gps);
      }
    } catch (e) {
      print(
        '[GPS] Poll error: $e',
      );
    } finally {
      client?.close(
        force: true,
      );

      _requestInProgress = false;
    }
  }

  void stop() {
    _timer?.cancel();

    _timer = null;

    _device = null;

    _requestInProgress = false;

    print(
      '[GPS] Polling stopped.',
    );
  }

  Future<void> dispose() async {
    stop();

    if (!_gpsController.isClosed) {
      await _gpsController.close();
    }
  }
}