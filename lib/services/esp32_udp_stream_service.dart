import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

class Esp32UdpStreamService {
  final int port;
  final String? expectedSourceIp;

  RawDatagramSocket? _socket;
  StreamSubscription<RawSocketEvent>? _subscription;

  final StreamController<Uint8List> _frameController =
      StreamController<Uint8List>.broadcast();

  bool _connected = false;
  bool get isConnected => _connected;

  Stream<Uint8List> get frames => _frameController.stream;

  // State reassembler frame UDP
  int _activeFrameId = -1;
  int _expectedChunks = 0;
  int _receivedCount = 0;
  List<Uint8List?> _chunks = [];

  Esp32UdpStreamService({required this.port, this.expectedSourceIp});

  Future<void> connect() async {
    await disconnect();

    try {
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        port,
        reuseAddress: true,
      );

      _connected = true;
      print('[ESP32-UDP] Listening on port $port');

      _subscription = _socket!.listen(
        _onSocketEvent,
        onError: (Object error, StackTrace stack) {
          print('[ESP32-UDP] Socket error: $error');
          _connected = false;
          if (!_frameController.isClosed) {
            _frameController.addError(error, stack);
          }
        },
        onDone: () {
          print('[ESP32-UDP] Socket closed');
          _connected = false;
        },
        cancelOnError: false,
      );
    } catch (e) {
      _connected = false;
      await disconnect();
      rethrow;
    }
  }

  void _onSocketEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;

    final socket = _socket;
    if (socket == null) return;

    // Kuras semua datagram yang masuk di buffer OS
    while (true) {
      final datagram = socket.receive();
      if (datagram == null) break;

      if (expectedSourceIp != null &&
          datagram.address.address != expectedSourceIp) {
        continue;
      }

      _processPacket(datagram.data);
    }
  }

  void _processPacket(Uint8List data) {
    if (data.length <= 6) return;

    final frameId = (data[0] << 8) | data[1];
    final chunkIdx = (data[2] << 8) | data[3];
    final totalChunks = (data[4] << 8) | data[5];

    if (totalChunks == 0 || chunkIdx >= totalChunks || totalChunks > 120) {
      return;
    }

    // Frame baru masuk: reset buffer frame sebelumnya
    if (frameId != _activeFrameId) {
      _activeFrameId = frameId;
      _expectedChunks = totalChunks;
      _receivedCount = 0;
      _chunks = List<Uint8List?>.filled(totalChunks, null);
    }

    if (chunkIdx < _chunks.length && _chunks[chunkIdx] == null) {
      _chunks[chunkIdx] = Uint8List.sublistView(data, 6);
      _receivedCount++;
    }

    // Semua potongan frame lengkap
    if (_receivedCount == _expectedChunks) {
      int totalBytes = 0;
      for (final chunk in _chunks) {
        if (chunk == null) return;
        totalBytes += chunk.length;
      }

      final fullFrame = Uint8List(totalBytes);
      int offset = 0;
      for (final chunk in _chunks) {
        fullFrame.setRange(offset, offset + chunk!.length, chunk);
        offset += chunk.length;
      }

      // Validasi dasar header JPEG (SOI: FF D8) sebelum dikirim ke UI & MediaPipe
      if (fullFrame.length >= 2 &&
          fullFrame[0] == 0xFF &&
          fullFrame[1] == 0xD8 &&
          !_frameController.isClosed) {
        _frameController.add(fullFrame);
      }

      _expectedChunks = 0;
      _receivedCount = 0;
    }
  }

  Future<void> disconnect() async {
    _connected = false;
    await _subscription?.cancel();
    _subscription = null;
    _socket?.close();
    _socket = null;

    _activeFrameId = -1;
    _expectedChunks = 0;
    _receivedCount = 0;
    _chunks = [];
  }

  Future<void> dispose() async {
    await disconnect();
    if (!_frameController.isClosed) {
      await _frameController.close();
    }
  }
}
