# kailasa-tvm-camera

Android app (Android 12 and newer) for photo proof of received items: take a
photo, type the item and weight, and save one stamped photo to the
gallery, in the "Kailasa TVM" album.

- [Requirements](docs/requirements.md)
- [Design and plan](docs/plan.md)

## Build

    flutter test
    flutter build apk --release

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.
Increase `version` in `pubspec.yaml` before sharing a new one.

## Toolchain

- JDK 17: `~/Android/jdk-17`
- Android SDK: `~/Android/Sdk`

Both are set with `flutter config --jdk-dir` and `--android-sdk`.

## Signing key

Release builds are signed with `~/Android/keys/kailasa-tvm.jks`. Its password
is in `android/key.properties`. Neither is in git. **Back up both**: without
them, a new version cannot be installed over the old one, and users would have
to uninstall first, losing their settings and the in-app gallery.
