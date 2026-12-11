import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kailasa_tvm_camera/photo_metadata.dart';
import 'package:kailasa_tvm_camera/stamp_text.dart';

void main() {
  final takenAt = DateTime(2026, 12, 11, 15, 4, 5);

  test('describes capture time, position and address', () {
    expect(photoTags(takenAt, const Place(12.5, -79.25, 'Main Road')), {
      'DateTimeOriginal': '2026:12:11 15:04:05',
      'GPSLatitudeRef': 'N',
      'GPSLatitude': '12/1,30/1,0/100',
      'GPSLongitudeRef': 'W',
      'GPSLongitude': '79/1,15/1,0/100',
      'ImageDescription': 'Main Road',
    });
    expect(photoTags(takenAt, null).keys, ['DateTimeOriginal']);
  });

  test('reads the capture time of a camera photo', () {
    final image = img.Image(width: 8, height: 8);
    image.exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(
      '2026:12:11 15:04:05',
    );
    expect(captureTime(img.encodeJpg(image)), takenAt);
  });

  test('has no capture time for a photo without metadata', () {
    expect(captureTime(img.encodeJpg(img.Image(width: 8, height: 8))), isNull);
  });
}
