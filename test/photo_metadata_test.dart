import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kailasa_tvm_camera/photo_metadata.dart';
import 'package:kailasa_tvm_camera/stamp_text.dart';

void main() {
  test('stores capture time, position and address in the photo', () {
    final takenAt = DateTime(2026, 12, 11, 15, 4, 5);
    final image = img.Image(width: 8, height: 8)
      ..exif = photoMetadata(takenAt, const Place(12.5, 79.25, 'Main Road'));
    final jpeg = img.encodeJpg(image);

    expect(captureTime(jpeg), takenAt);
    final exif = img.decodeJpgExif(jpeg)!;
    expect(exif.imageIfd['ImageDescription'].toString(), 'Main Road');
    expect(exif.gpsIfd[1].toString(), 'N');
    final latitude = exif.gpsIfd[2]!;
    expect([for (var i = 0; i < 3; i++) latitude.toDouble(i)], [12, 30, 0]);
  });

  test('has no capture time for a photo without metadata', () {
    expect(captureTime(img.encodeJpg(img.Image(width: 8, height: 8))), isNull);
  });
}
