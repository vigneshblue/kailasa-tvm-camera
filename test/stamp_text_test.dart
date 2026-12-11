import 'package:flutter_test/flutter_test.dart';
import 'package:kailasa_tvm_camera/stamp_text.dart';

void main() {
  final takenAt = DateTime(2026, 12, 11, 15, 4, 5);

  test('puts details, place name, time and coordinates on the photo', () {
    expect(
      stampLines(
        details: ' Rice 25 kg ',
        placeName: defaultPlaceName,
        takenAt: takenAt,
        place: const Place(12.5, 79.25, 'Main Road, Town'),
      ),
      [
        'Rice 25 kg',
        'Kailasa Thiruvannamalai',
        '11 Dec 2026, 03:04:05 PM',
        'Lat 12.500000, Long 79.250000',
      ],
    );
  });

  test('works without details, place name or location', () {
    expect(
      stampLines(details: ' ', placeName: ' ', takenAt: takenAt, place: null),
      ['', '11 Dec 2026, 03:04:05 PM'],
    );
  });
}
