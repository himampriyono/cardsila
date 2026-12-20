# Wicara AI / SIBI Assistance

This project is reconstructed from the supplied `sibi_assistance(1).zip` source.
The Dart application and Android MediaPipe implementation are retained as supplied.

## Android MediaPipe model

`HandLandmarkerBridge.kt` loads `hand_landmarker.task` from Android application assets.
The supplied archive contained the model under the Flutter root `assets/` directory only,
so the same model file is also placed at:

`android/app/src/main/assets/hand_landmarker.task`

The root copy is retained unchanged.

## Run

1. Install Flutter and Android SDK.
2. Open this folder as the Flutter project.
3. Run `flutter pub get`.
4. Connect an Android phone and run `flutter run`.

Flutter will create the machine-specific `android/local.properties` file as needed.

Package/application ID remains `com.example.sibi_assistance`, matching the supplied source.
