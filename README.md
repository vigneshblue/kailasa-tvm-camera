# kailasa-tvm-camera

Android app (Android 12 and newer) for photo proof of received items: take a
photo, pick the item, enter the weight, and save one stamped photo to the
gallery, in the "Kailasa TVM" album.

- [Requirements](docs/requirements.md)
- [Design and plan](docs/plan.md)

## Build

    flutter test
    ./build-apk

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.
Increase `version` in `pubspec.yaml` before sharing a new one.

Use `./build-apk`, not `flutter build apk`: without the activation secret the
APK refuses every key.

## Activation keys

    ./make-key <phone code shown by the app>

A key works only on that phone, must be entered within 48 hours and lasts 30
days from when it is made. The secret is in
`~/Android/keys/kailasa-license.json`, not in git. **Back it up.** A short key
means the secret is inside the APK, so someone with technical skill could
extract it.

## Toolchain

- JDK 17: `~/Android/jdk-17`
- Android SDK: `~/Android/Sdk`

Both are set with `flutter config --jdk-dir` and `--android-sdk`.

## Signing key

Release builds are signed with `~/Android/keys/kailasa-tvm.jks`. Its password
is in `android/key.properties`. Neither is in git. **Back up both**: without
them, a new version cannot be installed over the old one, and users would have
to uninstall first, losing their item list.
