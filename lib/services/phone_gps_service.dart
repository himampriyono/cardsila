import 'dart:async';

import 'package:geolocator/geolocator.dart';

class PhoneGpsService {
  Timer? _timer;

  bool _requestInProgress = false;

  Future<void> initialize() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('GPS smartphone tidak aktif.');
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('Izin lokasi ditolak.');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Izin lokasi ditolak permanen. '
        'Aktifkan melalui pengaturan Android.',
      );
    }
  }

  Future<Position?> getCurrentPosition() async {
    if (_requestInProgress) return null;

    _requestInProgress = true;

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      print(
        '[PHONE GPS] '
        'lat=${position.latitude} '
        'lon=${position.longitude} '
        'accuracy=${position.accuracy}m',
      );

      return position;
    } catch (e) {
      print('[PHONE GPS] Error: $e');
      return null;
    } finally {
      _requestInProgress = false;
    }
  }

  void start({required void Function(Position position) onPosition}) {
    stop();

    Future<void> poll() async {
      final position = await getCurrentPosition();

      if (position != null) {
        onPosition(position);
      }
    }

    poll();

    _timer = Timer.periodic(const Duration(seconds: 5), (_) => poll());

    print('[PHONE GPS] Polling started: 5 seconds');
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    stop();
  }
}
