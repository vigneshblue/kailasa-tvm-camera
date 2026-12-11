import 'dart:typed_data';

import 'package:intl/intl.dart';

import 'device.dart';
import 'photo_metadata.dart';
import 'stamp_text.dart';

/// Everything written on a photo, kept so the item details can be edited.
class SavedStamp {
  const SavedStamp({
    required this.details,
    required this.placeName,
    required this.takenAt,
    required this.position,
    this.place,
  });

  factory SavedStamp.fromJson(Map<String, dynamic> json) => SavedStamp(
    details: json['details'] as String,
    placeName: json['placeName'] as String,
    takenAt: DateTime.parse(json['takenAt'] as String),
    position:
        StampPosition.values.asNameMap()[json['position']] ??
        StampPosition.bottomLeft,
    place: json['latitude'] == null
        ? null
        : Place(
            (json['latitude'] as num).toDouble(),
            (json['longitude'] as num).toDouble(),
            json['address'] as String?,
          ),
  );

  final String details;
  final String placeName;
  final DateTime takenAt;
  final StampPosition position;

  /// Null when the location was not available.
  final Place? place;

  Map<String, dynamic> toJson() => {
    'details': details,
    'placeName': placeName,
    'takenAt': takenAt.toIso8601String(),
    'position': position.name,
    'latitude': place?.latitude,
    'longitude': place?.longitude,
    'address': place?.address,
  };

  SavedStamp withDetails(String details) => SavedStamp(
    details: details,
    placeName: placeName,
    takenAt: takenAt,
    position: position,
    place: place,
  );

  /// The file name, without extension.
  String get fileName {
    final safe = details.trim().replaceAll(RegExp(r'[/\\:*?"<>|]'), '-');
    // Cut short, because Android limits the length of file names.
    final start = String.fromCharCodes(safe.runes.take(60));
    final time = DateFormat('yyyyMMdd_HHmmss').format(takenAt);
    return '${start.isEmpty ? 'photo' : start}_$time';
  }

  /// Writes these details on [original], a photo without any text.
  Future<Uint8List> draw(Device device, Uint8List original) =>
      device.stampPhoto(
        original,
        stampLines(
          details: details,
          placeName: placeName,
          takenAt: takenAt,
          place: place,
        ),
        position,
        photoTags(takenAt, place),
      );
}
