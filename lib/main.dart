import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'home_screen.dart';
import 'license.dart';

// Set by ./build-apk. Without it, no key is accepted.
const _secret = String.fromEnvironment('LICENSE_SECRET');

void main() => runApp(
  CameraApp(
    device: const Device(),
    license: License(secret: _secret),
  ),
);

class CameraApp extends StatelessWidget {
  const CameraApp({super.key, required this.device, required this.license});

  final Device device;
  final License license;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kailasa TVM Camera',
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange),
      home: HomeScreen(device: device, license: license),
    );
  }
}
