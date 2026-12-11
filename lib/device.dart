import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'photo_metadata.dart';
import 'stamp_text.dart';

class Photo {
  const Photo(this.bytes, this.takenAt);

  final Uint8List bytes;
  final DateTime takenAt;
}

/// A photo saved earlier by this app.
class SavedPhoto {
  const SavedPhoto(this.name, this.image);

  final String name;
  final ImageProvider image;
}

/// The phone's camera, GPS and gallery. Tests replace this class.
class Device {
  const Device();

  Future<String> androidId() async {
    const channel = MethodChannel('kailasa/phone');
    return await channel.invokeMethod<String>('androidId') ?? '';
  }

  /// Opens the camera. Returns null if the user backs out.
  Future<Photo?> takePhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 92,
    );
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

  /// The app keeps its own copy, so earlier photos can be shown in the app
  /// without permission to read the phone's gallery.
  Future<void> keepCopy(Uint8List jpeg, String name) async {
    await File('${(await _folder()).path}/$name.jpg').writeAsBytes(jpeg);
  }

  /// Newest first.
  Future<List<SavedPhoto>> savedPhotos() async {
    final files = (await _folder()).listSync().whereType<File>().toList();
    final times = {for (final f in files) f.path: f.lastModifiedSync()};
    files.sort((a, b) => times[b.path]!.compareTo(times[a.path]!));
    return [
      for (final file in files)
        SavedPhoto(
          file.uri.pathSegments.last.replaceFirst('.jpg', ''),
          FileImage(file),
        ),
    ];
  }

  Future<Directory> _folder() async {
    final root = await getApplicationDocumentsDirectory();
    return Directory('${root.path}/photos').create();
  }
}

class LocationProblem implements Exception {
  const LocationProblem(this.message);

  final String message;
}
