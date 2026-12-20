import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/sibi_device.dart';

class SibiDeviceRegistrationListener {
  static const int port = 4210;

  RawDatagramSocket? _socket;

  StreamSubscription<RawSocketEvent>? _subscription;

  final StreamController<SibiDevice> _deviceController =
      StreamController<SibiDevice>.broadcast();

  Stream<SibiDevice> get devices => _deviceController.stream;

  Future<void> start() async {
    if (_socket != null) {
      return;
    }

    _socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      port,
      reuseAddress: true,
    );

    _socket!.broadcastEnabled = true;

    print(
      '[SIBI] UDP listener started '
      'on port $port',
    );

    _subscription = _socket!.listen(
      _onSocketEvent,
      onError: (Object error, StackTrace stack) {
        print(
          '[SIBI] UDP listener error: '
          '$error',
        );
      },
    );
  }

  void _onSocketEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) {
      return;
    }

    final socket = _socket;

    if (socket == null) {
      return;
    }

    final datagram = socket.receive();

    if (datagram == null) {
      return;
    }

    final sourceIp = datagram.address.address;

    final text = utf8.decode(datagram.data, allowMalformed: true);

    print(
      '[SIBI] Registration from '
      '$sourceIp: $text',
    );

    try {
      final decoded = jsonDecode(text);

      if (decoded is! Map) {
        return;
      }

      final type = decoded['type']?.toString();

      if (type != 'SIBI_REGISTER') {
        return;
      }

      final deviceId = decoded['device_id']?.toString();

      if (deviceId == null || deviceId.isEmpty) {
        return;
      }

      final ip = decoded['ip']?.toString();

      if (ip == null || ip.isEmpty) {
        return;
      }

      final apiPortValue = decoded['api_port'];

      final streamPortValue = decoded['stream_port'];

      final apiPort = apiPortValue is num ? apiPortValue.toInt() : 80;

      // final streamPort = streamPortValue is num ? streamPortValue.toInt() : 81;
      final streamPort = streamPortValue is num
          ? streamPortValue.toInt()
          : 5000;

      if (apiPort < 1 ||
          apiPort > 65535 ||
          streamPort < 1 ||
          streamPort > 65535) {
        print('[SIBI] Invalid port.');

        return;
      }

      final device = SibiDevice(
        deviceId: deviceId,
        address: InternetAddress(ip),
        apiPort: apiPort,
        streamPort: streamPort,
      );

      print(
        '[SIBI] Device registration: '
        '$device',
      );

      if (!_deviceController.isClosed) {
        _deviceController.add(device);
      }
    } catch (e) {
      print(
        '[SIBI] Invalid registration: '
        '$e',
      );
    }
  }

  Future<void> stop() async {
    await _subscription?.cancel();

    _subscription = null;

    _socket?.close();

    _socket = null;

    print('[SIBI] UDP listener stopped.');
  }

  Future<void> dispose() async {
    await stop();

    if (!_deviceController.isClosed) {
      await _deviceController.close();
    }
  }
}
