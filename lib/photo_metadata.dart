import 'dart:convert';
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

/// Metadata for a saved photo: capture time, GPS position and address.
img.ExifData photoMetadata(DateTime takenAt, Place? place) {
  final exif = img.ExifData();
  exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(
    _exifTime.format(takenAt),
  );
  if (place == null) return exif;
  final gps = exif.gpsIfd;
  gps[0x0001] = img.IfdValueAscii(place.latitude < 0 ? 'S' : 'N');
  gps[0x0002] = _degrees(place.latitude);
  gps[0x0003] = img.IfdValueAscii(place.longitude < 0 ? 'W' : 'E');
  gps[0x0004] = _degrees(place.longitude);
  final address = place.address;
  if (address != null) {
    // Stored as UTF-8 bytes, so non-English letters survive.
    exif.imageIfd['ImageDescription'] = img.IfdValueAscii(
      String.fromCharCodes(utf8.encode(address)),
    );
  }
  return exif;
}

/// EXIF stores a coordinate as degrees, minutes and seconds.
img.IfdValueRational _degrees(double value) {
  final hundredths = (value.abs() * 360000).round();
  return img.IfdValueRational.list([
    img.Rational(hundredths ~/ 360000, 1),
    img.Rational(hundredths % 360000 ~/ 6000, 1),
    img.Rational(hundredths % 6000, 100),
  ]);
}
