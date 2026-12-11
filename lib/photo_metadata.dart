import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';

import 'stamp_text.dart';

final _exifTime = DateFormat('yyyy:MM:dd HH:mm:ss');

/// The camera's capture time stored in [jpeg], or null if it has none.
DateTime? captureTime(Uint8List jpeg) {
  final value = img
      .decodeJpgExif(jpeg)
      ?.exifIfd['DateTimeOriginal']
      ?.toString()
      .trim();
  if (value == null) return null;
  try {
    return _exifTime.parseStrict(value);
  } on FormatException {
    return null;
  }
}

/// Metadata for a saved photo, as Android's ExifInterface names and values:
/// capture time, GPS position and address.
Map<String, String> photoTags(DateTime takenAt, Place? place) => {
  'DateTimeOriginal': _exifTime.format(takenAt),
  if (place != null) ...{
    'GPSLatitudeRef': place.latitude < 0 ? 'S' : 'N',
    'GPSLatitude': _degrees(place.latitude),
    'GPSLongitudeRef': place.longitude < 0 ? 'W' : 'E',
    'GPSLongitude': _degrees(place.longitude),
    if (place.address != null) 'ImageDescription': place.address!,
  },
};

/// EXIF writes a coordinate as degrees, minutes and seconds.
String _degrees(double value) {
  final hundredths = (value.abs() * 360000).round();
  return '${hundredths ~/ 360000}/1,${hundredths % 360000 ~/ 6000}/1,'
      '${hundredths % 6000}/100';
}
