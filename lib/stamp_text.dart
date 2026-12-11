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

/// The lines written on the photo. The first one is the heading.
List<String> stampLines({
  required String item,
  required String quantity,
  required String placeName,
  required DateTime takenAt,
  required Place? place,
}) {
  final amount = quantity.trim(); // Printed as typed, units included.
  return [
    amount.isEmpty ? item.trim() : '${item.trim()}: $amount',
    if (placeName.trim().isNotEmpty) placeName.trim(),
    DateFormat('dd MMM yyyy, hh:mm:ss a').format(takenAt),
    if (place != null)
      'Lat ${place.latitude.toStringAsFixed(6)}, '
          'Long ${place.longitude.toStringAsFixed(6)}',
  ];
}
