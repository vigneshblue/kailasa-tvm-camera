import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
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

final takenAt = DateTime.now().copyWith(millisecond: 0, microsecond: 0);

/// Gives one photo, then behaves as if the user backs out of the camera.
class FakeDevice extends Device {
  final saved = <String, Uint8List>{};
  var _photos = 1;

  @override
  Future<Photo?> takePhoto() async =>
      _photos-- > 0 ? Photo(whitePhoto(), takenAt) : null;

  @override
  Future<Photo?> recoverPhoto() async => null;

  @override
  Future<Place> locate() async => const Place(12.5, 79.25, 'Main Road');

  @override
  Future<void> saveToGallery(Uint8List jpeg, String name) async =>
      saved[name] = jpeg;

  @override
  Future<void> keepCopy(Uint8List jpeg, String name) async {}

  @override
  Future<List<SavedPhoto>> savedPhotos() async => [
    for (final e in saved.entries) SavedPhoto(e.key, MemoryImage(e.value)),
  ];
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
    await tester.enterText(find.byType(TextField).first, '25');
    expect(find.text('Kailasa Thiruvannamalai'), findsOneWidget);
    expect(find.text('Lat 12.500000, Long 79.250000'), findsOneWidget);

    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Drawing and encoding the stamp needs real async work.
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      for (var i = 0; i < 100 && device.saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();

    expect(device.saved.keys, [
      'Rice_${DateFormat('yyyyMMdd_HHmmss').format(takenAt)}',
    ]);
    expect(find.text('Take photo'), findsOneWidget);

    // Text is drawn at the bottom, with no background behind it.
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(device.saved.values.single);
      final image = (await codec.getNextFrame()).image;
      final bytes = (await image.toByteData())!;
      int red(int x, int y) => bytes.getUint8((y * image.width + x) * 4);
      expect((image.width, image.height), (600, 800));
      expect(red(5, 5), greaterThan(240));
      expect(red(595, 795), greaterThan(240));
      expect([
        for (var y = 600; y < 800; y++)
          for (var x = 0; x < 300; x++) red(x, y),
      ], contains(lessThan(80)));
    });

    await tester.tap(find.byTooltip('Saved photos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rice_'), findsOneWidget);
  });

  testWidgets('does not take a location long after the photo', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(CameraApp(device: OldPhotoDevice()));
    await tester.pumpAndSettle();

    expect(find.text('Retake'), findsOneWidget);
    expect(find.textContaining('Lat '), findsNothing);
  });
}

class OldPhotoDevice extends FakeDevice {
  @override
  Future<Photo?> recoverPhoto() async =>
      Photo(whitePhoto(), DateTime.now().subtract(const Duration(minutes: 10)));
}
