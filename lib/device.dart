import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'photo_metadata.dart';
import 'photo_stamper.dart';
import 'saved_stamp.dart';
import 'stamp_text.dart';

class Photo {
  const Photo(this.bytes, this.takenAt);

  final Uint8List bytes;
  final DateTime takenAt;
}

/// A photo saved earlier by this app.
class SavedPhoto {
  const SavedPhoto(this.name, this.image, [this.stamp]);

  final String name;
  final ImageProvider image;

  /// Null for photos saved before editing was possible.
  final SavedStamp? stamp;
}

/// The phone's camera, GPS and gallery. Tests replace this class.
class Device {
  const Device();

  /// Opens the camera. Returns null if the user backs out.
  Future<Photo?> takePhoto() async {
    // No size or quality limit, so the camera's own file is returned.
    final file = await ImagePicker().pickImage(source: ImageSource.camera);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return Photo(bytes, captureTime(bytes) ?? DateTime.now());
  }

  /// A photo taken just before Android closed the app to free memory.
  Future<Photo?> recoverPhoto() async {
    final file = (await ImagePicker().retrieveLostData()).file;
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return Photo(
      bytes,
      captureTime(bytes) ?? await File(file.path).lastModified(),
    );
  }

  /// Throws a [LocationProblem] with a message for the user.
  Future<Place> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationProblem('Turn on location, then try again.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationProblem(
        'Allow location for this app in phone Settings, then try again.',
      );
    }

    // A proof photo needs the precise position, not the approximate one.
    if (await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.reduced) {
      await Geolocator.requestPermission();
      if (await Geolocator.getLocationAccuracy() ==
          LocationAccuracyStatus.reduced) {
        throw const LocationProblem(
          'Allow precise location for this app in phone Settings.',
        );
      }
    }

    final Position position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } catch (_) {
      throw const LocationProblem(
        'Could not get the location. Try again, near a window if indoors.',
      );
    }
    return Place(
      position.latitude,
      position.longitude,
      await _address(position),
      position.timestamp.toLocal(),
    );
  }

  Future<String?> _address(Position position) async {
    try {
      final places = await Geocoding(locale: const Locale('en', 'IN'))
          .placemarkFromCoordinates(position.latitude, position.longitude)
          .timeout(const Duration(seconds: 8));
      if (places.isEmpty) return null;
      final p = places.first;
      final parts = <String>{
        for (final part in [
          p.street,
          p.subLocality,
          p.locality,
          p.administrativeArea,
          p.postalCode,
        ])
          if (part != null && part.isNotEmpty) part,
      };
      return parts.isEmpty ? null : parts.join(', ');
    } catch (_) {
      return null; // The coordinates are stamped on their own.
    }
  }

  Future<void> saveToGallery(Uint8List jpeg, String name) =>
      Gal.putImageBytes(jpeg, name: name, album: 'Kailasa TVM');

  /// Writes [lines] on [photo] and returns a JPEG carrying [tags]. Android does
  /// the work on the original, which keeps its size, colour profile and HDR.
  Future<Uint8List> stampPhoto(
    Uint8List photo,
    List<String> lines,
    StampPosition position,
    Map<String, String> tags,
  ) async {
    const channel = MethodChannel('kailasa/gallery');
    final size = await channel.invokeListMethod<int>('size', {'photo': photo});
    final overlay = await renderStampOverlay(
      Size(size![0].toDouble(), size[1].toDouble()),
      lines,
      position,
    );
    final jpeg = await channel.invokeMethod<Uint8List>('stamp', {
      'photo': photo,
      'overlay': overlay.png,
      'top': overlay.top,
      'tags': tags,
    });
    return jpeg!;
  }

  /// Removes this app's own photo from the phone's gallery.
  Future<void> deleteFromGallery(String name) async {
    const channel = MethodChannel('kailasa/gallery');
    await channel.invokeMethod<int>('delete', {'name': name});
  }

  /// The app keeps its own copies, so earlier photos can be shown and edited
  /// without permission to read the phone's gallery. [original] has no text.
  Future<void> keepCopy(
    Uint8List jpeg,
    String name,
    Uint8List original,
    SavedStamp stamp,
  ) async {
    await (await _file('originals', '$name.jpg')).writeAsBytes(original);
    await (await _file(
      'originals',
      '$name.json',
    )).writeAsString(jsonEncode(stamp.toJson()));
    await (await _file('photos', '$name.jpg')).writeAsBytes(jpeg);
  }

  Future<Uint8List> originalPhoto(String name) async =>
      (await _file('originals', '$name.jpg')).readAsBytes();

  Future<void> removeCopy(String name) async {
    for (final file in [
      await _file('photos', '$name.jpg'),
      await _file('originals', '$name.jpg'),
      await _file('originals', '$name.json'),
    ]) {
      if (await file.exists()) await file.delete();
    }
  }

  /// Newest first.
  Future<List<SavedPhoto>> savedPhotos() async {
    final root = await storageRoot();
    final folder = await Directory('${root.path}/photos').create();
    final photos = <(DateTime, SavedPhoto)>[];
    for (final file in folder.listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last.replaceFirst('.jpg', '');
      SavedStamp? stamp;
      try {
        final json = await (await _file(
          'originals',
          '$name.json',
        )).readAsString();
        stamp = SavedStamp.fromJson(jsonDecode(json) as Map<String, dynamic>);
      } catch (_) {
        // Saved by an older version, so it can only be viewed.
      }
      photos.add((
        stamp?.takenAt ?? file.lastModifiedSync(),
        SavedPhoto(name, FileImage(file), stamp),
      ));
    }
    photos.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final photo in photos) photo.$2];
  }

  Future<Directory> storageRoot() => getApplicationDocumentsDirectory();

  Future<File> _file(String folder, String name) async {
    final root = await storageRoot();
    final directory = await Directory('${root.path}/$folder').create();
    return File('${directory.path}/$name');
  }
}

class LocationProblem implements Exception {
  const LocationProblem(this.message);

  final String message;
}
