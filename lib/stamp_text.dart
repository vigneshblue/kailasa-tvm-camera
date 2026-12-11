import 'package:intl/intl.dart';

/// Where the block of text sits on the photo.
enum StampPosition {
  bottomLeft('Bottom left'),
  bottomRight('Bottom right'),
  topLeft('Top left'),
  topRight('Top right'),
  center('Center');

  const StampPosition(this.label);

  final String label;
}

const defaultPlaceName = 'Kailasa Thiruvannamalai';

/// Where a photo was taken. [address] is null when it could not be looked up.
class Place {
  const Place(this.latitude, this.longitude, [this.address, this.fixTime]);

  final double latitude;
  final double longitude;
  final String? address;

  /// The time reported with the location, used to spot a wrong phone clock.
  final DateTime? fixTime;
}

/// The lines written on the photo. The first is the heading, which is empty
/// when no item details were typed.
List<String> stampLines({
  required String details,
  required String placeName,
  required DateTime takenAt,
  required Place? place,
}) {
  return [
    details.trim(),
    if (placeName.trim().isNotEmpty) placeName.trim(),
    DateFormat('dd MMM yyyy, hh:mm:ss a').format(takenAt),
    if (place != null)
      'Lat ${place.latitude.toStringAsFixed(6)}, '
          'Long ${place.longitude.toStringAsFixed(6)}',
  ];
}
