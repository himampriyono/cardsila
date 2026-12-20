import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';


class NativeLandmark {
  final double x;
  final double y;
  final double z;

  const NativeLandmark({
    required this.x,
    required this.y,
    required this.z,
  });
}


class NativeHand {
  final List<NativeLandmark> landmarks;

  const NativeHand({
    required this.landmarks,
  });
}


class MediaPipeBridge {

  static const MethodChannel _methodChannel =
      MethodChannel(
    'sibi/hand_landmarker',
  );


  static const EventChannel _eventChannel =
      EventChannel(
    'sibi/hand_landmarker_events',
  );


  Stream<List<NativeHand>> get results {

    return _eventChannel
        .receiveBroadcastStream()
        .map(
          _parseResult,
        );
  }


  Future<void> initialize() async {

    await _methodChannel.invokeMethod(
      'initialize',
    );
  }


  Future<void> processJpeg(
    Uint8List jpeg,
  ) async {

    await _methodChannel.invokeMethod(
      'processJpeg',
      jpeg,
    );
  }


  Future<void> dispose() async {

    await _methodChannel.invokeMethod(
      'dispose',
    );
  }


  List<NativeHand> _parseResult(
    dynamic event,
  ) {

    final map =
        Map<dynamic, dynamic>.from(
      event as Map,
    );


    final rawHands =
        map['hands'] as List;


    return rawHands.map(
      (rawHand) {

        final handMap =
            Map<dynamic, dynamic>.from(
          rawHand as Map,
        );


        final rawLandmarks =
            handMap['landmarks']
                as List;


        final landmarks =
            rawLandmarks.map(
          (rawLandmark) {

            final landmarkMap =
                Map<dynamic, dynamic>.from(
              rawLandmark as Map,
            );


            return NativeLandmark(
              x: (
                landmarkMap['x']
                as num
              ).toDouble(),

              y: (
                landmarkMap['y']
                as num
              ).toDouble(),

              z: (
                landmarkMap['z']
                as num
              ).toDouble(),
            );
          },
        ).toList();


        return NativeHand(
          landmarks: landmarks,
        );
      },
    ).toList();
  }
}