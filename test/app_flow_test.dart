import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kailasa_tvm_camera/device.dart';
import 'package:kailasa_tvm_camera/main.dart';
import 'package:kailasa_tvm_camera/stamp_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List whitePhoto() {
  final image = img.Image(width: 600, height: 800);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  return img.encodeJpg(image);
}

/// Gives one photo, then behaves as if the user backs out of the camera.
class FakeDevice extends Device {
  final saved = <String, Uint8List>{};
  var _photos = 1;

  @override
  Future<Photo?> takePhoto() async =>
      _photos-- > 0 ? Photo(whitePhoto(), DateTime(2026, 12, 11, 9)) : null;

  @override
  Future<Photo?> recoverPhoto() async => null;

  @override
  Future<Place> locate() async => const Place(12.5, 79.25, 'Main Road');

  @override
  Future<void> saveToGallery(Uint8List jpeg, String name) async =>
      saved[name] = jpeg;
}

void main() {
  testWidgets('take a photo, add an item, save a stamped photo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    final device = FakeDevice();

    await tester.pumpWidget(CameraApp(device: device));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add new item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Rice');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '25');

    // Drawing and encoding the stamp needs real async work.
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      for (var i = 0; i < 100 && device.saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();

    expect(device.saved.keys, ['Rice_20261211_090000']);
    expect(find.text('Take photo'), findsOneWidget);

    // The bottom of the photo is darkened and the top is untouched.
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(device.saved.values.single);
      final image = (await codec.getNextFrame()).image;
      final bytes = (await image.toByteData())!;
      int red(int x, int y) => bytes.getUint8((y * image.width + x) * 4);
      expect((image.width, image.height), (600, 800));
      expect(red(5, 5), greaterThan(240));
      expect(red(595, 795), lessThan(140));
    });
  });
}
