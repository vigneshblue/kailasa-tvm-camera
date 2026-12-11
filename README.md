# Kailasa TVM Camera

Android app for photo proof of received items. Take a photo, type the item
details, and save one stamped photo.

## Download

**[Download the latest APK](https://github.com/vigneshblue/kailasa-tvm-camera/releases/latest/download/kailasa-tvm-camera.apk)**
(Android 12 and newer)

The repository is private, so sign in to GitHub with an account that has access.

1. Open the link on the phone and open the downloaded file.
2. Allow installing from that source when asked.
3. Turn off the watermark in the phone's camera settings, so the date does not
   appear twice.
4. Allow precise location when the app asks.

## Using the app

- **Take photo**, type the item details (optional), pick the text position and
  tap **Save**. The photo goes to the "Kailasa TVM" album.
- **Gallery** shows the saved photos. Swipe between them, pinch to zoom, and tap
  the pencil to correct the item details.
- Each photo carries the item details, location name, date, time, and latitude
  and longitude when available.

## Development

- [Requirements](docs/requirements.md)
- [Design and plan](docs/plan.md)

Build and test:

    flutter test
    flutter build apk --release

Toolchain: JDK 17 in `~/Android/jdk-17` and the Android SDK in `~/Android/Sdk`,
set with `flutter config --jdk-dir` and `--android-sdk`.

### Releasing a new version

Increase `version` in `pubspec.yaml`, build, then:

    cp build/app/outputs/flutter-apk/app-release.apk /tmp/kailasa-tvm-camera.apk
    gh release create v1.4.0 /tmp/kailasa-tvm-camera.apk --title "1.4.0"

Use the new version number, and keep the file name so the download link works.

### Signing key

Release builds are signed with `~/Android/keys/kailasa-tvm.jks`. Its password is
in `android/key.properties`. Neither is in git. **Back up both**: without them,
a new version cannot be installed over the old one, and users would have to
uninstall first, losing their settings and the in-app gallery.
