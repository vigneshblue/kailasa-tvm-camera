import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'photo_stamper.dart';
import 'stamp_text.dart';

/// The photo as it will be saved, drawn with the same code as the saved copy.
class StampPreview extends StatefulWidget {
  const StampPreview({
    super.key,
    required this.photo,
    required this.lines,
    required this.position,
  });

  final Uint8List photo;
  final List<String> lines;
  final StampPosition position;

  @override
  State<StampPreview> createState() => _StampPreviewState();
}

class _StampPreviewState extends State<StampPreview> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    // The preview does not need every pixel of the full photo.
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(widget.photo),
      getTargetSize: (width, height) => width > 3000 || height > 3000
          ? ui.TargetImageSize(
              width: width >= height ? 3000 : null,
              height: height > width ? 3000 : null,
            )
          : const ui.TargetImageSize(),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    if (!mounted) return image.dispose();
    setState(() => _image = image);
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return const SizedBox.expand();
    return Center(
      child: FittedBox(
        child: CustomPaint(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          painter: _StampPainter(image, widget.lines, widget.position),
        ),
      ),
    );
  }
}

class _StampPainter extends CustomPainter {
  _StampPainter(this.image, this.lines, this.position);

  final ui.Image image;
  final List<String> lines;
  final StampPosition position;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImage(image, Offset.zero, Paint());
    paintStamp(canvas, size, lines, position);
  }

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.image != image ||
      old.position != position ||
      !listEquals(old.lines, lines);
}
