# FlareMusic Flutter UI

The premium Flutter player is now embedded in the Android app. Flutter owns the redesigned presentation; the existing Android app continues to own Media3 playback, the media session, notification controls, background playback, and YouTube Music cookie login.

## Android integration

The Android launcher opens `PremiumPlayerActivity` (Flutter). The existing Compose experience remains available from the Flutter Library screen through **Open full music library**. This preserves the established YouTube Music sign-in and playlist workflows while the Flutter screens are migrated.

The MethodChannel `com.xin.flaremusic/player` supports:

- `getState`, `playerState` events
- `play`, `pause`, `next`, `previous`
- `seekTo`
- `getLibrary` and `playLocal` for on-device audio
- `openLegacy` to open the existing full-featured Android screens

## Build

The Android host uses Flutter add-to-app. Generate the host module before running Gradle:

```sh
flutter create --template module --org com.xin.flaremusic flutter_module
cp flutter/lib/main.dart flutter_module/lib/main.dart
# Configure flutter_module/pubspec.yaml with flutter.module.androidX: true
cd flutter_module && flutter pub get
cd ..
gradle assembleDebug
```

The GitHub Actions workflow performs this setup automatically, runs Flutter analysis/tests, and builds the Android APK.

The standalone `flutter/` directory remains the editable Dart source and test project; CI copies its app entry point into the generated add-to-app module.
