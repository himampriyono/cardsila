import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'services/mediapipe_bridge.dart';
import 'services/esp32_mjpeg_service.dart';

class Esp32TestPage extends StatefulWidget {
  const Esp32TestPage({super.key});

  @override
  State<Esp32TestPage> createState() => _Esp32TestPageState();
}

class _Esp32TestPageState extends State<Esp32TestPage> {
  late final Esp32MjpegService _stream;
  final MediaPipeBridge _mediapipe = MediaPipeBridge();

  StreamSubscription<List<NativeHand>>? _landmarkSubscription;

  List<NativeHand> _hands = [];

  StreamSubscription<Uint8List>? _subscription;

  Uint8List? _frame;

  bool _connected = false;

  String? _error;

  @override
  void initState() {
    super.initState();

    _stream = Esp32MjpegService(url: 'http://192.168.137.105/stream');

    _start();
  }

  Future<void> _start() async {
    try {
      await _mediapipe.initialize();

      _landmarkSubscription = _mediapipe.results.listen(
        (hands) {
          if (!mounted) {
            return;
          }

          setState(() {
            _hands = hands;
          });

          debugPrint(
            'MediaPipe hands: '
            '${hands.length}',
          );

          if (hands.isNotEmpty) {
            debugPrint(
              'Landmarks: '
              '${hands.first.landmarks.length}',
            );
          }
        },

        onError: (error) {
          debugPrint('MediaPipe error: $error');
        },
      );

      await _stream.connect();

      _subscription = _stream.frames.listen((frame) {
        if (!mounted) {
          return;
        }

        setState(() {
          _frame = frame;
          _connected = true;
        });

        // ==============================================
        // SEND JPEG TO MEDIAPIPE
        // ==============================================

        _mediapipe.processJpeg(frame);
      });

      if (!mounted) {
        return;
      }

      setState(() {
        _connected = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error = e.toString();
        _connected = false;
      });
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();

    _landmarkSubscription?.cancel();

    _mediapipe.dispose();

    _stream.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ESP32-CAM Test')),

      body: Center(
        child: Column(
          children: [
            // =================================================
            // STATUS
            // =================================================
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error ?? (_connected ? 'ESP32 CONNECTED' : 'CONNECTING...'),
                style: TextStyle(
                  color: _error != null ? Colors.red : Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            // =================================================
            // FRAME
            // =================================================
            Expanded(
              child: _frame == null
                  ? const Center(child: CircularProgressIndicator())
                  : InteractiveViewer(
                      child: Image.memory(
                        _frame!,
                        gaplessPlayback: true,
                        fit: BoxFit.contain,
                        width: double.infinity,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
