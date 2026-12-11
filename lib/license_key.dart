// Activation keys, shared by the app and tool/make_key.dart.
//
// A key is 12 characters: 5 for the minute it was made, then 7 of an
// HMAC over that minute and the phone code.
import 'dart:convert';

import 'package:crypto/crypto.dart';

/// No I, L, O or U, which are easy to misread.
const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
final _epoch = DateTime.utc(2026);

String _encode(List<int> values) => values.map((v) => _alphabet[v]).join();

/// Upper case, without dashes or spaces, with look-alike letters corrected.
String _clean(String text) => text
    .toUpperCase()
    .replaceAll(RegExp(r'[\s-]'), '')
    .replaceAll('O', '0')
    .replaceAll(RegExp('[IL]'), '1');

String _grouped(String text) =>
    [for (var i = 0; i < text.length; i += 4) text.substring(i, i + 4)]
        .join('-');

/// The code a phone shows, derived from its Android ID.
String phoneCodeFor(String androidId) {
  final hash = sha256.convert(utf8.encode(androidId)).bytes;
  return _grouped(_encode([for (final byte in hash.take(8)) byte % 32]));
}

/// Whether [text] looks like a phone code.
bool isPhoneCode(String text) {
  final code = _clean(text);
  return code.length == 8 && code.split('').every(_alphabet.contains);
}

String _signature(String secret, String phoneCode, String time) {
  final mac = Hmac(sha256, utf8.encode(secret));
  final hash = mac.convert(utf8.encode('${_clean(phoneCode)}:$time')).bytes;
  return _encode([for (final byte in hash.take(7)) byte % 32]);
}

String makeKey(String secret, String phoneCode, DateTime issued) {
  var minutes = issued.toUtc().difference(_epoch).inMinutes;
  final digits = List.filled(5, 0);
  for (var i = 4; i >= 0; i--) {
    digits[i] = minutes % 32;
    minutes ~/= 32;
  }
  final time = _encode(digits);
  return _grouped('$time${_signature(secret, phoneCode, time)}');
}

/// When [key] was made, or null if it is not a key for this phone.
DateTime? readKey(String secret, String phoneCode, String key) {
  final text = _clean(key);
  if (secret.isEmpty || text.length != 12) return null;
  final time = text.substring(0, 5);
  if (_signature(secret, phoneCode, time) != text.substring(5)) return null;
  var minutes = 0;
  for (final character in time.split('')) {
    final value = _alphabet.indexOf(character);
    if (value < 0) return null;
    minutes = minutes * 32 + value;
  }
  return _epoch.add(Duration(minutes: minutes));
}
