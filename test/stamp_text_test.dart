import 'package:flutter_test/flutter_test.dart';
import 'package:kailasa_tvm_camera/stamp_text.dart';

void main() {
  final takenAt = DateTime(2026, 12, 11, 15, 4, 5);

  test('puts item, weight, place name, time and coordinates on the photo', () {
    expect(
      stampLines(
        item: 'Rice',
        quantity: '25.5',
        unit: 'kg',
        placeName: defaultPlaceName,
        takenAt: takenAt,
        place: const Place(12.5, 79.25, 'Main Road, Town'),
      ),
      [
        'Rice: 25.5 kg',
        'Kailasa Thiruvannamalai',
        '11 Dec 2026, 03:04:05 PM',
        'Lat 12.500000, Long 79.250000',
      ],
    );
  });

  test('leaves out an empty weight and an empty place name', () {
    final lines = stampLines(
      item: 'Broom',
      quantity: ' ',
      unit: 'kg',
      placeName: ' ',
      takenAt: takenAt,
      place: const Place(1, 2),
    );
    expect(lines.first, 'Broom');
    expect(lines, hasLength(3));
  });

  test('accepts only numbers above zero as a weight', () {
    expect(parseQuantity('1.25'), 1.25);
    for (final bad in [
      '',
      'abc',
      '1,500',
      '1,25',
      '0',
      '-1',
      'NaN',
      'Infinity',
    ]) {
      expect(parseQuantity(bad), isNull, reason: bad);
    }
  });
}
