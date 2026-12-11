import 'package:flutter_test/flutter_test.dart';
import 'package:kailasa_tvm_camera/license.dart';
import 'package:kailasa_tvm_camera/license_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const secret = 'test secret';
  final code = phoneCodeFor('abc123');
  final made = DateTime(2026, 12, 11, 10, 30);
  late DateTime now;
  late License license;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = made.add(const Duration(hours: 1));
    license = License(secret: secret, clock: () => now);
  });

  Future<LicenseState> state() async => (await license.check()).state;

  test('a short key carries the time it was made', () {
    final key = makeKey(secret, code, made);
    expect(key, matches(r'^\w{4}-\w{4}-\w{4}$'));
    expect(readKey(secret, code, key), made.toUtc());
    // Typed in lower case without dashes.
    final typed = key.toLowerCase().replaceAll('-', '');
    expect(readKey(secret, code, typed), made.toUtc());
  });

  test('a key works only for its phone and secret', () {
    final key = makeKey(secret, code, made);
    expect(readKey(secret, phoneCodeFor('other'), key), isNull);
    expect(readKey('other secret', code, key), isNull);
    expect(readKey('', code, makeKey('', code, made)), isNull);
  });

  test('lasts 30 calendar days from when it was made', () async {
    expect(await state(), LicenseState.none);
    expect(await license.activate(code, makeKey(secret, code, made)), isNull);
    now = made.add(const Duration(days: 29, hours: 23));
    expect(await state(), LicenseState.active);
    now = made.add(const Duration(days: 30, minutes: 1));
    expect(await state(), LicenseState.expired);
  });

  test('must be entered within 48 hours', () async {
    now = made.add(const Duration(hours: 49));
    expect(
      await license.activate(code, makeKey(secret, code, made)),
      contains('48 hours'),
    );
    expect(await state(), LicenseState.none);
  });

  test('locks when the clock goes back, until corrected or renewed', () async {
    final key = makeKey(secret, code, made);
    await license.activate(code, key);
    now = made.add(const Duration(days: 40));
    expect(await state(), LicenseState.expired);

    now = made.add(const Duration(days: 5));
    expect(await state(), LicenseState.clockWrong);
    // The old key cannot be used to get round it.
    expect(await license.activate(code, key), contains('already used'));

    now = made.add(const Duration(days: 41));
    expect(await state(), LicenseState.expired);

    final newKey = makeKey(secret, code, now);
    expect(await license.activate(code, newKey), isNull);
    expect(await state(), LicenseState.active);
  });
}
