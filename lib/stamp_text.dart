import 'package:intl/intl.dart';

const units = ['kg', 'g', 'litre', 'pieces'];

/// Where a photo was taken. [address] is null when it could not be looked up.
class Place {
  const Place(this.latitude, this.longitude, [this.address]);

  final double latitude;
  final double longitude;
  final String? address;
}

/// Parses a typed weight or quantity. Returns null unless it is above zero.
double? parseQuantity(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  return value != null && value.isFinite && value > 0 ? value : null;
}

/// The lines written on the photo. The first one is the heading.
List<String> stampLines({
  required String item,
  required String quantity,
  required String unit,
  required DateTime takenAt,
  required Place place,
}) {
  final amount = quantity.trim().replaceAll(',', '.');
  return [
    amount.isEmpty ? item : '$item: $amount $unit',
    DateFormat('dd MMM yyyy, hh:mm:ss a').format(takenAt),
    if (place.address != null) place.address!,
    'Lat ${place.latitude.toStringAsFixed(6)}, '
        'Long ${place.longitude.toStringAsFixed(6)}',
  ];
}
