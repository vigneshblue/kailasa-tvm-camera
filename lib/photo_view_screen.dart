import 'package:material_ui/material_ui.dart';

/// One photo, full screen. Pinch to zoom and drag to move around.
class PhotoViewScreen extends StatelessWidget {
  const PhotoViewScreen({super.key, required this.image, this.title});

  final ImageProvider image;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(title ?? 'Photo')),
      body: InteractiveViewer(
        maxScale: 8,
        child: SizedBox.expand(
          child: Image(image: image, fit: BoxFit.contain),
        ),
      ),
    );
  }
}
