import 'dart:async';
import 'dart:io';
import 'dart:typed_data';


class Esp32MjpegService {
  final String url;

  HttpClient? _client;
  HttpClientResponse? _response;

  StreamSubscription<List<int>>? _subscription;

  final StreamController<Uint8List> _frameController =
      StreamController<Uint8List>.broadcast();

  List<int> _buffer = [];

  bool _connected = false;

  bool get isConnected => _connected;

  Stream<Uint8List> get frames => _frameController.stream;


  Esp32MjpegService({
    required this.url,
  });


  // ==========================================================
  // CONNECT
  // ==========================================================

  Future<void> connect() async {
    await disconnect();

    _client = HttpClient();

    _client!.connectionTimeout =
        const Duration(seconds: 10);

    _client!.idleTimeout =
        const Duration(seconds: 30);


    final uri = Uri.parse(url);


    print(
      '[ESP32] Connecting: $url',
    );


    try {
      final request = await _client!.getUrl(
        uri,
      );


      request.headers.set(
        HttpHeaders.acceptHeader,
        'multipart/x-mixed-replace',
      );


      _response = await request.close();


      if (_response!.statusCode != 200) {
        throw HttpException(
          'HTTP ${_response!.statusCode}',
          uri: uri,
        );
      }


      _connected = true;


      print(
        '[ESP32] Connected',
      );


      _subscription = _response!.listen(
        _onData,
        onError: _onError,
        onDone: _onDone,
        cancelOnError: false,
      );

    } catch (e) {
      _connected = false;

      await disconnect();

      rethrow;
    }
  }


  // ==========================================================
  // RECEIVE STREAM
  // ==========================================================

  void _onData(
    List<int> data,
  ) {
    _buffer.addAll(data);

    _extractFrames();
  }


  // ==========================================================
  // EXTRACT JPEG FRAMES
  //
  // JPEG:
  //
  // START = FF D8
  // END   = FF D9
  // ==========================================================

  void _extractFrames() {
    while (true) {
      final start = _findJpegStart();

      if (start == -1) {
        _cleanupBuffer();

        return;
      }


      final end = _findJpegEnd(
        start + 2,
      );


      if (end == -1) {
        // Frame belum lengkap.
        //
        // Buang data sebelum JPEG start
        // agar buffer tidak terus membesar.

        if (start > 0) {
          _buffer = _buffer.sublist(
            start,
          );
        }

        return;
      }


      final jpeg = Uint8List.fromList(
        _buffer.sublist(
          start,
          end + 2,
        ),
      );


      _buffer = _buffer.sublist(
        end + 2,
      );


      if (jpeg.isNotEmpty) {
        _frameController.add(
          jpeg,
        );
      }
    }
  }


  // ==========================================================
  // FIND JPEG START
  // ==========================================================

  int _findJpegStart() {
    for (
      int i = 0;
      i < _buffer.length - 1;
      i++
    ) {
      if (
        _buffer[i] == 0xFF &&
        _buffer[i + 1] == 0xD8
      ) {
        return i;
      }
    }

    return -1;
  }


  // ==========================================================
  // FIND JPEG END
  // ==========================================================

  int _findJpegEnd(
    int start,
  ) {
    for (
      int i = start;
      i < _buffer.length - 1;
      i++
    ) {
      if (
        _buffer[i] == 0xFF &&
        _buffer[i + 1] == 0xD9
      ) {
        return i;
      }
    }

    return -1;
  }


  // ==========================================================
  // BUFFER CLEANUP
  // ==========================================================

  void _cleanupBuffer() {
    // Simpan byte terakhir kalau dia 0xFF.
    //
    // Bisa saja itu awal dari JPEG marker
    // yang baru datang separuh.

    if (
      _buffer.isNotEmpty &&
      _buffer.last == 0xFF
    ) {
      _buffer = [0xFF];
    } else {
      _buffer.clear();
    }
  }


  // ==========================================================
  // ERROR
  // ==========================================================

  void _onError(
    Object error,
    StackTrace stack,
  ) {
    print(
      '[ESP32] Stream error: $error',
    );

    _connected = false;
  }


  // ==========================================================
  // DONE
  // ==========================================================

  void _onDone() {
    print(
      '[ESP32] Stream disconnected',
    );

    _connected = false;
  }


  // ==========================================================
  // DISCONNECT
  // ==========================================================

  Future<void> disconnect() async {
    _connected = false;

    await _subscription?.cancel();

    _subscription = null;

    _response = null;

    _buffer.clear();

    _client?.close(
      force: true,
    );

    _client = null;
  }


  // ==========================================================
  // DISPOSE
  // ==========================================================

  Future<void> dispose() async {
    await disconnect();

    await _frameController.close();
  }
}