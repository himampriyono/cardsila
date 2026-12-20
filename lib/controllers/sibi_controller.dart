import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/sibi_device.dart';
import '../models/sibi_prediction.dart';
// import '../services/esp32_mjpeg_service.dart';
import '../services/esp32_udp_stream_service.dart';
import '../services/mediapipe_bridge.dart';
import '../services/sibi_classifier.dart';
import '../services/sibi_device_registration.dart';
import '../services/sibi_prediction_service.dart';
import '../models/sibi_gps.dart';
import '../services/sibi_gps_service.dart';
import '../services/mqtt_service.dart';
import 'package:geolocator/geolocator.dart';
import '../services/phone_gps_service.dart';
import '../services/horn_detector_service.dart';

import 'package:flutter/services.dart';

class SibiController extends ChangeNotifier {
  static const MethodChannel _backgroundServiceChannel = MethodChannel(
    'wicara/background_service',
  );
  // ==========================================================
  // SERVICES
  // ==========================================================

  final MediaPipeBridge _mediapipe = MediaPipeBridge();

  final SibiClassifier _classifier = SibiClassifier();

  final SibiDeviceRegistrationListener _registrationListener =
      SibiDeviceRegistrationListener();

  final SibiPredictionService _predictionService = SibiPredictionService();

  final SibiGpsService _gpsService = SibiGpsService();

  final PhoneGpsService _phoneGpsService = PhoneGpsService();

  final HornDetectorService _hornDetectorService = HornDetectorService();

  final HttpClient _vibratorHttpClient = HttpClient();

  String? _lastLedColor;
  bool _showingGestureLed = false;
  Timer? _gestureLedTimer;
  Timer? _ledRedDebounceTimer;
  Future<void> _ledRequestQueue = Future<void>.value();
  

  final SibiMqttService _mqttService = SibiMqttService(
    host: 'cb9489044134424d94de27a4ad446db6.s1.eu.hivemq.cloud',

    port: 8883,

    clientId: 'wicara ai esp',

    username: 'wicara_ai_2',

    password: '12345678',
  );

  // ==========================================================
  // DEVICE
  // ==========================================================

  SibiDevice? _device;

  SibiDevice? get device => _device;

  SibiGps? _gps;

  SibiGps? get gps => _gps;

  StreamSubscription<SibiGps>? _gpsSubscription;

  StreamSubscription<HornDetectionResult>? _hornEventSubscription;

  // Phone GPS
  SibiGps? _phoneGps;

  DateTime? _espGpsUpdatedAt;
  DateTime? _phoneGpsUpdatedAt;

  // GPS publisher
  Timer? _gpsPublishTimer;

  static const Duration _gpsFreshness = Duration(seconds: 15);

  static const Duration _gpsPublishInterval = Duration(seconds: 5);

  final ValueNotifier<SibiGps?> _trackingPosition = ValueNotifier<SibiGps?>(
    null,
  );

  ValueListenable<SibiGps?> get trackingPosition => _trackingPosition;

  void _refreshTrackingPosition() {
    _trackingPosition.value = _selectGps();
  }

  // ==========================================================
  // BATTERY
  // ==========================================================

  Timer? _batteryTimer;

  double _batteryVoltage = 0.0;
  int _batteryPercentage = 0;
  bool _batteryValid = false;

  double get batteryVoltage => _batteryVoltage;
  int get batteryPercentage => _batteryPercentage;
  bool get batteryValid => _batteryValid;

  // Mic

  // ==========================================================
  // STREAM
  // ==========================================================

  // Esp32MjpegService? _stream;
  Esp32UdpStreamService? _stream;

  final ValueNotifier<Uint8List?> frameNotifier = ValueNotifier<Uint8List?>(
    null,
  );

  Uint8List? get frame => frameNotifier.value;
  // Uint8List? _frame;

  // Uint8List? get frame => _frame;

  // ==========================================================
  // LANDMARKS
  // ==========================================================

  List<NativeHand> _hands = [];

  List<NativeHand> get hands => List.unmodifiable(_hands);

  // ==========================================================
  // PREDICTION
  // ==========================================================

  static const double _gestureConfidenceThreshold = 0.70;
  static const int _requiredStablePredictions = 3;

  String? _candidateGestureLabel;
  int _candidateGestureHits = 0;

  String? _lastConfirmedGestureLabel;

  SibiPrediction? _prediction;

  SibiPrediction? get prediction => _prediction;

  // ==========================================================
  // SUBSCRIPTIONS
  // ==========================================================

  StreamSubscription<Uint8List>? _frameSubscription;

  StreamSubscription<List<NativeHand>>? _landmarkSubscription;

  StreamSubscription<SibiDevice>? _registrationSubscription;

  // ==========================================================
  // VIDEO WATCHDOG
  // ==========================================================

  Timer? _videoWatchdogTimer;

  DateTime? _lastVideoFrame;

  static const Duration _videoTimeout = Duration(seconds: 10);

  // ==========================================================
  // CONNECTION GENERATION
  // ==========================================================

  int _connectionGeneration = 0;

  bool _connecting = false;

  bool _connected = false;

  bool get connected => _connected;

  // ==========================================================
  // PROCESSING
  // ==========================================================

  bool _processingFrame = false;

  // ==========================================================
  // INITIALIZATION
  // ==========================================================

  bool _initializing = true;

  bool get initializing => _initializing;

  String? _error;

  String? get error => _error;

  // ==========================================================
  // STREAM FPS
  // ==========================================================

  int _streamFrameCount = 0;

  int _streamFps = 0;

  int get streamFps => _streamFps;

  DateTime _lastStreamFpsTime = DateTime.now();

  // ==========================================================
  // PREVIEW LIMIT
  // ==========================================================

  DateTime _lastPreviewUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  static const Duration _previewInterval = Duration(milliseconds: 66);

  // ==========================================================
  // INFERENCE LIMIT
  // ==========================================================

  DateTime _lastInferenceTime = DateTime.fromMillisecondsSinceEpoch(0);

  static const Duration _inferenceInterval = Duration(milliseconds: 150);

  // ==========================================================
  // INFERENCE FPS
  // ==========================================================

  int _inferenceFrameCount = 0;

  int _inferenceFps = 0;

  int get inferenceFps => _inferenceFps;

  DateTime _lastInferenceFpsTime = DateTime.now();

  // ==========================================================
  // INITIALIZE
  // ==========================================================

  Future<void> initialize() async {
    try {
      debugPrint('Loading SIBI TFLite...');

      await _classifier.load();

      debugPrint('SIBI TFLite loaded.');

      debugPrint('Initializing MediaPipe...');

      await _mediapipe.initialize();

      await startPhoneGpsTest();

      // startHornAudioTest();

      // await initializeHornYamnet();

      await startHornDetection();

      // Start Android foreground service.
      try {
        await _backgroundServiceChannel.invokeMethod<bool>('start');
        debugPrint('[BACKGROUND] Foreground service started.');
      } catch (e) {
        debugPrint('[BACKGROUND] Failed to start service: $e');
      }

      debugPrint('MediaPipe initialized.');

      _landmarkSubscription = _mediapipe.results.listen(
        _onLandmarks,
        onError: (Object error, StackTrace stack) {
          debugPrint(
            'MediaPipe stream error: '
            '$error',
          );
        },
      );

      debugPrint('[SIBI] Starting UDP registration listener...');

      await _registrationListener.start();

      _registrationSubscription = _registrationListener.devices.listen(
        _onDeviceRegistration,
        onError: (Object error, StackTrace stack) {
          debugPrint(
            '[SIBI] Registration listener error: '
            '$error',
          );
        },
      );

      _startVideoWatchdog();

      // final mqttConnected = await _mqttService.connect();

      // if (mqttConnected) {
      //   _mqttService.startDummyGpsTest();
      // }

      _initializing = false;
      _error = null;

      notifyListeners();

      debugPrint('[SIBI] Waiting for ESP32 registration...');
    } catch (e, stack) {
      debugPrint('SIBI INIT ERROR: $e');

      debugPrint('$stack');

      _initializing = false;
      _connected = false;
      _error = e.toString();

      notifyListeners();
    }
  }

  // ==========================================================
  // VIDEO WATCHDOG
  // ==========================================================

  void _startVideoWatchdog() {
    _videoWatchdogTimer?.cancel();

    _videoWatchdogTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _checkVideoHealth();
    });
  }

  void _checkVideoHealth() {
    if (_initializing) {
      return;
    }

    if (!_connected) {
      return;
    }

    final lastFrame = _lastVideoFrame;

    if (lastFrame == null) {
      return;
    }

    final age = DateTime.now().difference(lastFrame);

    if (age < _videoTimeout) {
      return;
    }

    debugPrint(
      '[SIBI] Video stream stale for '
      '${age.inMilliseconds} ms.',
    );

    _handleDeviceOffline();
  }

  // ==========================================================
  // DEVICE REGISTRATION
  // ==========================================================

  Future<void> _onDeviceRegistration(SibiDevice device) async {
    debugPrint(
      '[SIBI] Device registration: '
      '$device',
    );

    if (device.deviceId != 'SIBI-001') {
      debugPrint(
        '[SIBI] Ignored device: '
        '${device.deviceId}',
      );

      return;
    }

    if (_connecting) {
      return;
    }

    final sameDevice =
        _device != null &&
        _device!.deviceId == device.deviceId &&
        _device!.address.address == device.address.address &&
        _device!.apiPort == device.apiPort &&
        _device!.streamPort == device.streamPort;

    if (sameDevice && _connected) {
      return;
    }

    await _connectToDevice(device);
  }

  // ==========================================================
  // CONNECT TO DEVICE
  // ==========================================================

  Future<void> _connectToDevice(SibiDevice device) async {
    if (_connecting) {
      return;
    }

    _connecting = true;

    final int generation = ++_connectionGeneration;

    try {
      debugPrint(
        '[SIBI] Connecting to '
        '${device.streamUrl}',
      );

      debugPrint(
        '[SIBI] Connection generation: '
        '$generation',
      );

      await _frameSubscription?.cancel();

      _frameSubscription = null;

      await _stream?.dispose();

      _stream = null;

      _lastVideoFrame = null;

      _processingFrame = false;

      _predictionService.reset();

      _prediction = null;

      if (_connected) {
        _connected = false;
        notifyListeners();
      }

      // final stream = Esp32MjpegService(url: device.streamUrl);
      final stream = Esp32UdpStreamService(
        port: device.streamPort,
        expectedSourceIp: device.address.address,
      );

      await stream.connect();

      if (generation != _connectionGeneration) {
        debugPrint(
          '[SIBI] Ignoring obsolete connection '
          'generation $generation.',
        );

        await stream.dispose();

        return;
      }

      _device = device;

      _stream = stream;

      _frameSubscription = stream.frames.listen(
        _onFrame,
        onError: (Object error, StackTrace stack) {
          if (generation != _connectionGeneration) {
            debugPrint(
              '[SIBI] Ignoring stale stream error '
              '(generation $generation).',
            );

            return;
          }

          debugPrint(
            '[SIBI] Stream error: '
            '$error',
          );

          _handleConnectionLost(error.toString(), generation);
        },
        onDone: () {
          if (generation != _connectionGeneration) {
            debugPrint(
              '[SIBI] Ignoring stale stream disconnect '
              '(generation $generation).',
            );

            return;
          }

          debugPrint('[SIBI] Stream disconnected.');

          _handleConnectionLost('ESP32 stream disconnected.', generation);
        },
      );

      _gpsSubscription?.cancel();

      // _gpsSubscription = _gpsService.gps.listen((gps) {
      //   _gps = gps;

      //   _espGpsUpdatedAt = DateTime.now();

      //   _refreshTrackingPosition();

      //   // debugPrint(
      //   //   '[SIBI] GPS updated: '
      //   //   'valid=${gps.valid} '
      //   //   'lat=${gps.latitude.toStringAsFixed(6)} '
      //   //   'lon=${gps.longitude.toStringAsFixed(6)} '
      //   //   'alt=${gps.altitude.toStringAsFixed(2)} '
      //   //   'speed=${gps.speed.toStringAsFixed(2)} '
      //   //   'sat=${gps.satellites}',
      //   // );

      //   // _mqttService.publishGps(gps);

      //   notifyListeners();
      // });

      // _mqttService.connect();

      // _gpsService.start(device);

      final mqttConnected = await _mqttService.connect();

      debugPrint(
        '[SIBI] MQTT connection: '
        '${mqttConnected ? "CONNECTED" : "DISCONNECTED"}',
      );

      _startGpsPublisher();

      // _gpsService.start(device);

      _connected = true;
      _error = null;

      _lastLedColor = null;
      _setLedRed();

      _startBatteryPolling();

      notifyListeners();

      debugPrint(
        '[SIBI] Connected successfully: '
        '${device.address.address}',
      );
    } catch (e) {
      if (generation != _connectionGeneration) {
        debugPrint(
          '[SIBI] Ignoring obsolete connection error '
          '(generation $generation).',
        );

        return;
      }

      debugPrint(
        '[SIBI] Connection failed: '
        '$e',
      );

      _handleConnectionLost(
        'Gagal menghubungkan ke '
        '${device.address.address}: $e',
        generation,
      );
    } finally {
      _connecting = false;
    }
  }

  SibiGps? _selectGps() {
    final now = DateTime.now();

    // Prioritas pertama: GPS ESP32
    final espGps = _gps;
    final espUpdatedAt = _espGpsUpdatedAt;

    if (espGps != null &&
        espGps.valid &&
        espUpdatedAt != null &&
        now.difference(espUpdatedAt) <= _gpsFreshness) {
      return espGps;
    }

    // Fallback: GPS smartphone
    final phoneGps = _phoneGps;
    final phoneUpdatedAt = _phoneGpsUpdatedAt;

    if (phoneGps != null &&
        phoneGps.valid &&
        phoneUpdatedAt != null &&
        now.difference(phoneUpdatedAt) <= _gpsFreshness) {
      return phoneGps;
    }

    return null;
  }

  void _publishSelectedGps() {
    final gps = _selectGps();

    if (gps == null) {
      debugPrint('[SIBI] No valid GPS source available.');
      return;
    }

    debugPrint(
      '[SIBI] Publishing GPS: '
      'source=${gps.source} '
      'lat=${gps.latitude.toStringAsFixed(6)} '
      'lon=${gps.longitude.toStringAsFixed(6)}',
    );

    _mqttService.publishGps(gps);
  }

  void _startGpsPublisher() {
    _gpsPublishTimer?.cancel();

    // Publish pertama langsung.
    _publishSelectedGps();

    // Selanjutnya setiap 5 detik.
    _gpsPublishTimer = Timer.periodic(
      _gpsPublishInterval,
      (_) => _publishSelectedGps(),
    );

    debugPrint('[SIBI] GPS publisher started: 5 seconds');
  }

  Future<void> startHornDetection() async {
    try {
      _hornDetectorService.results.listen((result) {
        // debugPrint(
        //   '[HORN RESULT] '
        //   '${result.bestLabel} '
        //   '${result.bestScore.toStringAsFixed(4)}',
        // );

        // for (final prediction in result.top5) {
        //   debugPrint(
        //     '[HORN TOP5] '
        //     '${prediction.label}: '
        //     '${prediction.score.toStringAsFixed(4)}',
        //   );
        // }
      });

      _hornDetectorService.confirmedEvents.listen((result) {
        debugPrint(
          '[HORN EVENT] DETECTED: '
          '${result.bestLabel} '
          '${result.bestScore.toStringAsFixed(4)}',
        );

        unawaited(_activateVibrator());
      });

      await _hornDetectorService.start();
    } catch (e, stackTrace) {
      debugPrint('[HORN] Initialization failed: $e');
      debugPrint('$stackTrace');
    }
  }

  bool _vibratorRequestInProgress = false;

  Future<void> _activateVibrator() async {
    final device = _device;

    if (device == null || !_connected) {
      debugPrint('[VIBRATOR] ESP32 not connected.');
      return;
    }

    if (_vibratorRequestInProgress) {
      return;
    }

    _vibratorRequestInProgress = true;

    try {
      final uri = Uri.parse(
        '${device.apiUrl}/api/control',
      ).replace(queryParameters: {'vibrator': '1'});

      final request = await _vibratorHttpClient
          .getUrl(uri)
          .timeout(const Duration(seconds: 5));

      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );

      await response.drain<void>();

      if (response.statusCode == 200) {
        debugPrint('[VIBRATOR] ON command successful.');
      } else {
        debugPrint('[VIBRATOR] HTTP error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('[VIBRATOR] Request failed: $e');
    } finally {
      _vibratorRequestInProgress = false;
    }
  }

  Future<bool> setVolume(int volume) async {
    final device = _device;

    if (device == null || !_connected) {
      return false;
    }

    if (volume < 0 || volume > 30) {
      return false;
    }

    try {
      final uri = Uri.parse(
        '${device.apiUrl}/api/volume',
      ).replace(queryParameters: {'value': volume.toString()});

      final request = await _vibratorHttpClient
          .getUrl(uri)
          .timeout(const Duration(seconds: 5));

      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );

      await response.drain<void>();

      if (response.statusCode == 200) {
        debugPrint('[VOLUME] Set to $volume');
        return true;
      }

      debugPrint('[VOLUME] HTTP error: ${response.statusCode}');
      return false;
    } catch (e) {
      debugPrint('[VOLUME] Request failed: $e');
      return false;
    }
  }

  void _setLedColor(int r, int g, int b) {
    final colorKey = '$r,$g,$b';

    if (_lastLedColor == colorKey) return;
    _lastLedColor = colorKey;

    final device = _device;
    if (device == null || !_connected) return;

    _ledRequestQueue = _ledRequestQueue.catchError((_) {}).then((_) async {
      try {
        final uri = Uri.parse(
          '${device.apiUrl}/api/rgb',
        ).replace(queryParameters: {'r': '$r', 'g': '$g', 'b': '$b'});

        final request = await _vibratorHttpClient
            .getUrl(uri)
            .timeout(const Duration(seconds: 5));

        final response = await request.close().timeout(
          const Duration(seconds: 5),
        );

        await response.drain<void>();

        if (response.statusCode != 200) {
          debugPrint('[LED] HTTP error: ${response.statusCode}');
        } else {
          debugPrint('[LED] RGB: $colorKey');
        }
      } catch (e) {
        debugPrint('[LED] Request failed: $e');
      }
    });
  }

  void _setLedRed() {
    _gestureLedTimer?.cancel();
    _showingGestureLed = false;
    _setLedColor(255, 0, 0);
  }

  void _setLedGreen() {
    if (!_showingGestureLed) {
      _setLedColor(0, 255, 0);
    }
  }

  void _setLedBlue() {
    _gestureLedTimer?.cancel();
    _showingGestureLed = true;

    _setLedColor(0, 0, 255);

    _gestureLedTimer = Timer(const Duration(milliseconds: 900), () {
      _showingGestureLed = false;

      if (!_connected) return;

      if (_hands.isNotEmpty) {
        _setLedGreen();
      } else {
        _setLedRed();
      }
    });
  }

  Future<bool> setRgb(int red, int green, int blue) async {
    final device = _device;

    if (device == null || !_connected) {
      return false;
    }

    if ([red, green, blue].any((v) => v < 0 || v > 255)) {
      return false;
    }

    try {
      final uri = Uri.parse('${device.apiUrl}/api/rgb').replace(
        queryParameters: {
          'r': red.toString(),
          'g': green.toString(),
          'b': blue.toString(),
        },
      );

      final request = await _vibratorHttpClient
          .getUrl(uri)
          .timeout(const Duration(seconds: 5));

      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );

      await response.drain<void>();

      if (response.statusCode == 200) {
        debugPrint('[RGB] Set to R:$red G:$green B:$blue');
        return true;
      }

      debugPrint('[RGB] HTTP error: ${response.statusCode}');
      return false;
    } catch (e) {
      debugPrint('[RGB] Request failed: $e');
      return false;
    }
  }

  void _startBatteryPolling() {
    _batteryTimer?.cancel();

    _fetchBattery();

    _batteryTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _fetchBattery(),
    );
  }

  Future<void> _fetchBattery() async {
    final device = _device;

    if (device == null || !_connected) return;

    try {
      final request = await _vibratorHttpClient
          .getUrl(Uri.parse('${device.apiUrl}/api/battery'))
          .timeout(const Duration(seconds: 3));

      final response = await request.close().timeout(
        const Duration(seconds: 3),
      );

      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode != 200) return;

      final data = jsonDecode(body) as Map<String, dynamic>;

      _batteryValid = data['valid'] == true;
      _batteryVoltage = (data['voltage'] as num?)?.toDouble() ?? 0.0;
      _batteryPercentage = (data['percentage'] as num?)?.toInt() ?? 0;

      notifyListeners();
    } catch (e) {
      debugPrint('[BATTERY] Read failed: $e');
    }
  }

  // ==========================================================
  // CONNECTION LOST
  // ==========================================================

  void _handleConnectionLost(String message, int generation) {
    if (generation != _connectionGeneration) {
      debugPrint(
        '[SIBI] Ignoring stale connection loss '
        '(generation $generation).',
      );

      return;
    }

    _connected = false;

    _gpsSubscription?.cancel();
    _gpsSubscription = null;

    _gpsService.stop();

    _gps = null;
    _refreshTrackingPosition();

    _error = message;

    notifyListeners();
  }

  // ==========================================================
  // DEVICE OFFLINE
  // ==========================================================

  Future<void> _handleDeviceOffline() async {
    ++_connectionGeneration;

    debugPrint(
      '[SIBI] ESP32 offline. '
      'Cleaning connection...',
    );

    await _frameSubscription?.cancel();

    _frameSubscription = null;

    await _stream?.dispose();

    _stream = null;

    _gpsSubscription?.cancel();

    _gpsSubscription = null;

    _gpsService.stop();

    _gps = null;

    _refreshTrackingPosition();

    _processingFrame = false;

    _lastVideoFrame = null;

    _predictionService.reset();

    _prediction = null;

    // _frame = null;
    frameNotifier.value = null;

    _hands = [];

    _streamFps = 0;

    _inferenceFps = 0;

    _connected = false;

    _error =
        'ESP32 offline. '
        'Menunggu reconnect...';

    notifyListeners();

    debugPrint('[SIBI] Waiting for next ESP32 registration...');
  }

  // ==========================================================
  // FRAME
  // ==========================================================

  void _onFrame(Uint8List frame) {
    if (_initializing) {
      return;
    }

    _lastVideoFrame = DateTime.now();

    final now = _lastVideoFrame!;

    _streamFrameCount++;

    final streamElapsed = now.difference(_lastStreamFpsTime);

    if (streamElapsed.inMilliseconds >= 1000) {
      _streamFps = _streamFrameCount;

      _streamFrameCount = 0;

      _lastStreamFpsTime = now;

      notifyListeners();
    }

    final previewElapsed = now.difference(_lastPreviewUpdate);

    if (previewElapsed >= _previewInterval) {
      _lastPreviewUpdate = now;

      // _frame = frame;

      // if (!_connected) {
      //   _connected = true;
      // }

      // notifyListeners();

      frameNotifier.value = frame;

      if (!_connected) {
        _connected = true;
        notifyListeners();
      }
    }

    final inferenceElapsed = now.difference(_lastInferenceTime);

    if (inferenceElapsed < _inferenceInterval) {
      return;
    }

    _lastInferenceTime = now;

    if (_processingFrame) {
      return;
    }

    _processingFrame = true;

    _sendFrameToMediaPipe(frame);
  }

  // ==========================================================
  // SEND FRAME TO MEDIAPIPE
  // ==========================================================

  Future<void> _sendFrameToMediaPipe(Uint8List frame) async {
    try {
      await _mediapipe.processJpeg(frame);
    } catch (e) {
      debugPrint(
        'MediaPipe process error: '
        '$e',
      );
    } finally {
      _processingFrame = false;
    }
  }

  // ==========================================================
  // MEDIAPIPE RESULT
  // ==========================================================

  bool _validateGesture(SibiPrediction prediction) {
    // Confidence tidak memenuhi batas.
    if (prediction.confidence < _gestureConfidenceThreshold) {
      _candidateGestureLabel = null;
      _candidateGestureHits = 0;

      return false;
    }

    // Prediksi berubah: mulai menghitung dari awal.
    if (_candidateGestureLabel != prediction.label) {
      _candidateGestureLabel = prediction.label;
      _candidateGestureHits = 1;
    } else {
      _candidateGestureHits++;
    }

    // debugPrint(
    //   '[GESTURE VALIDATION] '
    //   '${prediction.label} '
    //   '$_candidateGestureHits/$_requiredStablePredictions',
    // );

    // Belum stabil.
    if (_candidateGestureHits < _requiredStablePredictions) {
      return false;
    }

    // Gesture yang sama sudah pernah dikonfirmasi.
    if (_lastConfirmedGestureLabel == prediction.label) {
      return false;
    }

    // Gesture baru berhasil dikonfirmasi.
    _lastConfirmedGestureLabel = prediction.label;

    debugPrint(
      '[GESTURE CONFIRMED] '
      '${prediction.label} '
      '${(prediction.confidence * 100).toStringAsFixed(2)}%',
    );

    return true;
  }

  void _onLandmarks(List<NativeHand> hands) {
    _inferenceFrameCount++;

    final now = DateTime.now();

    final elapsed = now.difference(_lastInferenceFpsTime);

    if (elapsed.inMilliseconds >= 1000) {
      _inferenceFps = _inferenceFrameCount;

      _inferenceFrameCount = 0;

      _lastInferenceFpsTime = now;

      notifyListeners();
    }

    if (hands.isEmpty) {
      final shouldNotify = _hands.isNotEmpty || _prediction != null;

      _hands = [];
      _prediction = null;

      _candidateGestureLabel = null;
      _candidateGestureHits = 0;
      _lastConfirmedGestureLabel = null;

      _setLedRed();

      if (shouldNotify) {
        notifyListeners();
      }

      return;
    }

    final hand = hands.first;

    _setLedGreen();

    try {
      // ======================================================
      // NORMALIZATION
      //
      // PERSIS DENGAN IMPLEMENTASI LAMA.
      // ======================================================

      final features = _normalizeLandmarks(hand);

      // ======================================================
      // DEBUG FEATURE SEMENTARA
      // ======================================================

      // debugPrint(
      //   'FEATURES[0..8]: '
      //   '${features.take(9).toList()}',
      // );

      // ======================================================
      // CLASSIFIER
      // ======================================================

      final prediction = _classifier.predict(features);

      _hands = hands;

      // debugPrint(
      //   '[GESTURE RAW] '
      //   '${prediction.label} '
      //   '${(prediction.confidence * 100).toStringAsFixed(2)}%',
      // );

      // Hanya hasil yang lolos validasi yang diteruskan.
      if (_validateGesture(prediction)) {
        _prediction = prediction;

        notifyListeners();

        _sendPrediction(prediction);
        _setLedBlue();
      }
    } catch (e) {
      debugPrint(
        'SIBI inference error: '
        '$e',
      );
    }
  }

  // ==========================================================
  // NORMALIZE LANDMARKS
  //
  // INI SAMA DENGAN KODE LAMA DI main.dart.
  // JANGAN DIUBAH DULU.
  // ==========================================================

  List<double> _normalizeLandmarks(NativeHand hand) {
    final landmarks = hand.landmarks;

    if (landmarks.length != 21) {
      throw Exception(
        'Expected 21 landmarks, '
        'got ${landmarks.length}',
      );
    }

    final wrist = landmarks[0];

    final coords = <double>[];

    for (final landmark in landmarks) {
      final x = landmark.x - wrist.x;

      final y = landmark.y - wrist.y;

      final z = landmark.z - wrist.z;

      coords.add(x);
      coords.add(y);
      coords.add(z);
    }

    double maxDistance = 0.0;

    for (int i = 0; i < coords.length; i += 3) {
      final x = coords[i];

      final y = coords[i + 1];

      final z = coords[i + 2];

      final distance = math.sqrt(x * x + y * y + z * z);

      if (distance > maxDistance) {
        maxDistance = distance;
      }
    }

    if (maxDistance < 1e-8) {
      maxDistance = 1.0;
    }

    final normalized = coords.map((value) => value / maxDistance).toList();

    if (normalized.length != 63) {
      throw Exception(
        'Expected 63 features, '
        'got ${normalized.length}',
      );
    }

    return normalized;
  }

  // ==========================================================
  // SEND PREDICTION
  // ==========================================================

  Future<void> _sendPrediction(SibiPrediction prediction) async {
    final device = _device;

    if (device == null) {
      return;
    }

    if (!_connected) {
      return;
    }

    await _predictionService.send(device: device, prediction: prediction);
  }

  // OTHER
  Future<void> startPhoneGpsTest() async {
    try {
      await _phoneGpsService.initialize();

      _phoneGpsService.start(
        onPosition: (position) {
          _phoneGps = SibiGps(
            deviceId: 'SIBI-001',
            source: 'phone',
            valid: true,
            latitude: position.latitude,
            longitude: position.longitude,
            altitude: position.altitude,
            speed: position.speed,
            satellites: 0,
          );

          _phoneGpsUpdatedAt = position.timestamp;

          _refreshTrackingPosition();
          // debugPrint(
          //   '[SIBI] PHONE GPS stored: '
          //   'lat=${position.latitude.toStringAsFixed(6)} '
          //   'lon=${position.longitude.toStringAsFixed(6)} '
          //   'accuracy=${position.accuracy.toStringAsFixed(1)}m',
          // );
        },
      );
    } catch (e) {
      debugPrint('[SIBI] PHONE GPS ERROR: $e');
    }
  }

  Future<void> activateVibrator() async {
    final device = _device;

    if (device == null || !_connected) {
      return;
    }

    try {
      final uri = Uri.parse(
        '${device.apiUrl}/api/control',
      ).replace(queryParameters: {'motor': '1'});

      final request = await HttpClient().getUrl(uri);
      final response = await request.close();

      debugPrint('[HORN] Vibrator command sent: HTTP ${response.statusCode}');
    } catch (e) {
      debugPrint('[HORN] Vibrator command failed: $e');
    }
  }

  // ==========================================================
  // DISPOSE
  // ==========================================================

  @override
  void dispose() {
    _videoWatchdogTimer?.cancel();

    _frameSubscription?.cancel();

    _landmarkSubscription?.cancel();

    _registrationSubscription?.cancel();

    _gpsSubscription?.cancel();

    _registrationListener.dispose();

    _mediapipe.dispose();

    _classifier.dispose();

    _predictionService.dispose();

    _stream?.dispose();

    _gpsService.dispose();

    _phoneGpsService.dispose();

    _gpsPublishTimer?.cancel();

    _hornDetectorService.dispose();

    _hornEventSubscription?.cancel();

    _vibratorHttpClient.close(force: true);

    _trackingPosition.dispose();

    _batteryTimer?.cancel();

    frameNotifier.dispose();

    // Stop Android foreground service.
    unawaited(
      _backgroundServiceChannel.invokeMethod<bool>('stop').catchError((
        Object error,
      ) {
        debugPrint('[BACKGROUND] Failed to stop service: $error');
        return false;
      }),
    );

    super.dispose();
  }
}
