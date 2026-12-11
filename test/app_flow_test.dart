import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:kailasa_tvm_camera/device.dart';
import 'package:kailasa_tvm_camera/main.dart';
import 'package:kailasa_tvm_camera/photo_stamper.dart';
import 'package:kailasa_tvm_camera/saved_stamp.dart';
import 'package:kailasa_tvm_camera/stamp_preview.dart';
import 'package:kailasa_tvm_camera/stamp_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List whitePhoto() {
  final image = img.Image(width: 600, height: 800);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  return img.encodeJpg(image);
}

final takenAt = DateTime.now().copyWith(millisecond: 0, microsecond: 0);

Future<CameraApp> startApp(WidgetTester tester, Device device) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1080, 2400);
  addTearDown(tester.view.reset);
  return CameraApp(device: device);
}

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

  final stamps = <String, SavedStamp>{};
  final originals = <String, Uint8List>{};

  /// Does in Dart what Android does on the phone.
  @override
  Future<Uint8List> stampPhoto(
    Uint8List photo,
    List<String> lines,
    StampPosition position,
    Map<String, String> tags,
  ) async {
    final image = img.decodeJpg(photo)!;
    final overlay = await renderStampOverlay(
      Size(image.width.toDouble(), image.height.toDouble()),
      lines,
      position,
    );
    img.compositeImage(image, img.decodePng(overlay.png)!, dstY: overlay.top);
    return img.encodeJpg(image);
  }

  @override
  Future<void> keepCopy(
    Uint8List jpeg,
    String name,
    Uint8List original,
    SavedStamp stamp,
  ) async {
    originals[name] = original;
    stamps[name] = stamp;
  }

  @override
  Future<Uint8List> originalPhoto(String name) async => originals[name]!;

  @override
  Future<void> removeCopy(String name) async {
    originals.remove(name);
    stamps.remove(name);
  }

  @override
  Future<void> deleteFromGallery(String name) async => saved.remove(name);

  @override
  Future<List<SavedPhoto>> savedPhotos() async => [
    for (final e in saved.entries)
      SavedPhoto(e.key, MemoryImage(e.value), stamps[e.key]),
  ];
}

void main() {
  testWidgets('take a photo, add an item, save a stamped photo', (
    tester,
  ) async {
    final device = FakeDevice();
    await tester.pumpWidget(await startApp(tester, device));
    await tester.pumpAndSettle();
    // The camera does not open by itself.
    expect(find.text('Gallery'), findsOneWidget);
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Rice 25 kg');
    expect(find.text('Kailasa Thiruvannamalai'), findsOneWidget);
    expect(find.text('Lat 12.500000, Long 79.250000'), findsOneWidget);

    // Decoding the photo for the preview needs real async work.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
    final painted = find.descendant(
      of: find.byType(StampPreview),
      matching: find.byType(CustomPaint),
    );
    expect(painted, findsOneWidget);

    await tester.tap(find.byType(StampPreview));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bottom left'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Top right').last);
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
      'Rice 25 kg_${DateFormat('yyyyMMdd_HHmmss').format(takenAt)}',
    ]);
    expect(find.text('Take photo'), findsOneWidget);

    // Text is drawn at the top right, with no background behind it.
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(device.saved.values.single);
      final image = (await codec.getNextFrame()).image;
      final bytes = (await image.toByteData())!;
      int red(int x, int y) => bytes.getUint8((y * image.width + x) * 4);
      expect((image.width, image.height), (600, 800));
      expect(red(5, 5), greaterThan(240));
      expect(red(595, 5), greaterThan(240));
      expect([
        for (var y = 0; y < 200; y++)
          for (var x = 300; x < 600; x++) red(x, y),
      ], contains(lessThan(80)));
      expect([
        for (var y = 600; y < 800; y++)
          for (var x = 0; x < 600; x++) red(x, y),
      ], everyElement(greaterThan(240)));
    });

    // A second, older photo to swipe to.
    device.saved['Dal_20261210_090000'] = device.saved.values.single;
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Rice 25 kg_'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);

    // Editing replaces the photo; the date stays the same.
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Dal 5 kg');
    final edited = 'Dal 5 kg_${DateFormat('yyyyMMdd_HHmmss').format(takenAt)}';
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      for (var i = 0; i < 100 && !device.saved.containsKey(edited); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.text(edited), findsOneWidget);
    expect(find.text('Photo updated'), findsOneWidget);
    expect(device.saved.keys, isNot(contains(startsWith('Rice 25 kg_'))));
    expect(device.stamps.keys, [edited]);
    expect(device.stamps[edited]!.takenAt, takenAt);
  });

  testWidgets('saves without a location long after the photo', (tester) async {
    final device = OldPhotoDevice();
    await tester.pumpWidget(await startApp(tester, device));
    await tester.pumpAndSettle();
    expect(find.textContaining('Too long'), findsOneWidget);
    expect(find.textContaining('Lat '), findsNothing);

    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      for (var i = 0; i < 100 && device.saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(device.saved.keys.single, startsWith('photo_'));
    expect(device.stamps.values.single.place, isNull);
  });
}

class OldPhotoDevice extends FakeDevice {
  @override
  Future<Photo?> recoverPhoto() async =>
      Photo(whitePhoto(), DateTime.now().subtract(const Duration(minutes: 10)));
}
