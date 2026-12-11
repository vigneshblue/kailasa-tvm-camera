import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import 'stamp_text.dart';

class Photo {
  const Photo(this.bytes, this.takenAt);

  final Uint8List bytes;
  final DateTime takenAt;
}

/// The phone's camera, GPS and gallery. Tests replace this class.
class Device {
  const Device();

  /// Opens the camera. Returns null if the user backs out.
  Future<Photo?> takePhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 92,
    );
    if (file == null) return null;
    return Photo(await file.readAsBytes(), DateTime.now());
  }

  /// A photo taken just before Android closed the app to free memory.
  Future<Photo?> recoverPhoto() async {
    final file = (await ImagePicker().retrieveLostData()).file;
    if (file == null) return null;
    return Photo(
      await file.readAsBytes(),
      await File(file.path).lastModified(),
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
    );
  }

  Future<String?> _address(Position position) async {
    try {
      final places = await Geocoding()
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
}

class LocationProblem implements Exception {
  const LocationProblem(this.message);

  final String message;
}
