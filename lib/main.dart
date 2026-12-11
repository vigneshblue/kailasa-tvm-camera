import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'home_screen.dart';

void main() => runApp(const CameraApp(device: Device()));

class CameraApp extends StatelessWidget {
  const CameraApp({super.key, required this.device});

  final Device device;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kailasa TVM Camera',
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange),
      home: HomeScreen(device: device),
    );
  }
}
