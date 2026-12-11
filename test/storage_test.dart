import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kailasa_tvm_camera/device.dart';
import 'package:kailasa_tvm_camera/saved_stamp.dart';
import 'package:kailasa_tvm_camera/stamp_text.dart';

class TempDevice extends Device {
  TempDevice(this.root);

  final Directory root;

  @override
  Future<Directory> storageRoot() async => root;
}

void main() {
  test('keeps what is needed to edit a photo, and removes it', () async {
    final root = await Directory.systemTemp.createTemp('storage_test');
    addTearDown(() => root.delete(recursive: true));
    final device = TempDevice(root);
    final stamp = SavedStamp(
      details: 'Rice 25 kg',
      placeName: 'Temple',
      takenAt: DateTime(2026, 12, 11, 9),
      position: StampPosition.topRight,
      place: const Place(12.5, 79.25, 'Main Road'),
    );
    final original = Uint8List.fromList([1, 2, 3]);

    await device.keepCopy(original, 'a', original, stamp);
    // A photo saved by an earlier version has no details.
    await File('${root.path}/photos/old.jpg').writeAsBytes([4]);

    final photos = await device.savedPhotos();
    expect(photos.map((p) => p.name), containsAll(['a', 'old']));
    final saved = photos.firstWhere((p) => p.name == 'a').stamp!;
    expect(saved.toJson(), stamp.toJson());
    expect(photos.firstWhere((p) => p.name == 'old').stamp, isNull);
    expect(await device.originalPhoto('a'), original);

    await device.removeCopy('a');
    expect((await device.savedPhotos()).map((p) => p.name), ['old']);
  });

  test('makes a safe, short file name', () {
    String name(String details) => SavedStamp(
      details: details,
      placeName: '',
      takenAt: DateTime(2026, 12, 11, 9),
      position: StampPosition.center,
    ).fileName;

    expect(name('1/2 kg: salt'), '1-2 kg- salt_20261211_090000');
    expect(name(''), 'photo_20261211_090000');
    expect(name('அ' * 100).length, 60 + '_20261211_090000'.length);
  });
}
