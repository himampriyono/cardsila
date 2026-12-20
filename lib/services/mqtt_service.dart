import 'dart:async';
import 'dart:convert';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../models/sibi_gps.dart';

class SibiMqttService {
  SibiMqttService({
    required this.host,
    required this.port,
    required this.clientId,
    required this.username,
    required this.password,
  });

  final String host;
  final int port;
  final String clientId;

  final String username;
  final String password;

  MqttServerClient? _client;

  Timer? _reconnectTimer;

  bool _connecting = false;

  bool _disposed = false;

  bool get connected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  // ==========================================================
  // CONNECT
  // ==========================================================

  Future<bool> connect() async {
    if (_disposed) {
      return false;
    }

    if (connected) {
      return true;
    }

    if (_connecting) {
      return false;
    }

    _connecting = true;

    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    final client = MqttServerClient.withPort(host, clientId, port);

    client.logging(on: false);

    client.keepAlivePeriod = 30;

    client.connectTimeoutPeriod = 5000;

    // ========================================================
    // TLS
    // ========================================================

    client.secure = true;

    client.port = port;

    client.onBadCertificate = (dynamic _) => false;

    // ========================================================
    // CALLBACK
    // ========================================================

    client.onConnected = () {
      print('[MQTT] Connected.');
    };

    client.onDisconnected = () {
      print('[MQTT] Disconnected.');

      if (!_disposed) {
        _scheduleReconnect();
      }
    };

    client.onSubscribed = (String topic) {
      print('[MQTT] Subscribed: $topic');
    };

    _client = client;

    try {
      await client.connect(username, password);

      if (!connected) {
        print(
          '[MQTT] Connection failed: '
          '${client.connectionStatus}',
        );

        _scheduleReconnect();

        return false;
      }

      return true;
    } catch (e) {
      print('[MQTT] Connect error: $e');

      _scheduleReconnect();

      return false;
    } finally {
      _connecting = false;
    }
  }

  // ==========================================================
  // PUBLISH GPS
  // ==========================================================

  bool publishGps(SibiGps gps) {
    final client = _client;

    if (client == null || !connected) {
      print(
        '[MQTT] GPS not published: '
        'client disconnected.',
      );

      return false;
    }

    final topic = 'sibi/${gps.deviceId}/gps';

    final payload = jsonEncode({
      'device_id': gps.deviceId,

      'timestamp': DateTime.now().toUtc().toIso8601String(),

      'valid': gps.valid,

      'source': gps.source,

      'latitude': gps.latitude,

      'longitude': gps.longitude,

      'altitude': gps.altitude,

      'speed': gps.speed,

      'satellites': gps.satellites,
    });

    final builder = MqttClientPayloadBuilder();

    builder.addString(payload);

    client.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);

    print(
      '[MQTT] GPS published: '
      '$topic',
    );

    return true;
  }

  // ==========================================================
  // RECONNECT
  // ==========================================================

  void _scheduleReconnect() {
    if (_disposed) {
      return;
    }

    if (connected) {
      return;
    }

    if (_reconnectTimer != null) {
      return;
    }

    _reconnectTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (_disposed) {
        _reconnectTimer?.cancel();
        _reconnectTimer = null;

        return;
      }

      if (connected) {
        _reconnectTimer?.cancel();
        _reconnectTimer = null;

        return;
      }

      if (_connecting) {
        return;
      }

      print('[MQTT] Trying reconnect...');

      final success = await connect();

      if (success) {
        _reconnectTimer?.cancel();
        _reconnectTimer = null;
      }
    });
  }

  // ==========================================================
  // DISCONNECT
  // ==========================================================

  void disconnect() {
    _reconnectTimer?.cancel();

    _reconnectTimer = null;

    final client = _client;

    _client = null;

    client?.disconnect();
  }

  // ==========================================================
  // DISPOSE
  // ==========================================================

  void dispose() {
    _disposed = true;

    _reconnectTimer?.cancel();

    _reconnectTimer = null;

    disconnect();
  }
}
