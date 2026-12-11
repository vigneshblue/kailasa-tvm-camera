// Prints an activation key. Run it with ./make-key <phone code>.
import 'dart:convert';
import 'dart:io';

import 'package:kailasa_tvm_camera/license_key.dart';

void main(List<String> args) {
  final code = args.join();
  if (!isPhoneCode(code)) {
    stderr.writeln('Usage: ./make-key <phone code, such as ABCD-1234>');
    exit(64);
  }
  final file = File(
    '${Platform.environment['HOME']}/Android/keys/kailasa-license.json',
  );
  final secret = (jsonDecode(file.readAsStringSync()) as Map)['LICENSE_SECRET'];
  final now = DateTime.now();
  String day(DateTime d) => d.toString().substring(0, 16);
  stdout
    ..writeln('Key:         ${makeKey(secret as String, code, now)}')
    ..writeln('Enter before: ${day(now.add(const Duration(hours: 48)))}')
    ..writeln('Works until:  ${day(now.add(const Duration(days: 30)))}');
}
