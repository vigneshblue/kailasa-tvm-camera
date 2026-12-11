import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

import 'stamp_text.dart';

/// Writes [lines] on [photo] and returns a JPEG carrying [exif].
Future<Uint8List> stampPhoto(
  Uint8List photo,
  List<String> lines,
  img.ExifData exif, [
  StampPosition position = StampPosition.bottomLeft,
]) async {
  // The codec applies the camera's rotation tag.
  final codec = await ui.instantiateImageCodec(photo);
  final source = (await codec.getNextFrame()).image;
  final width = source.width;
  final height = source.height;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImage(source, Offset.zero, Paint());
  paintStamp(
    canvas,
    Size(width.toDouble(), height.toDouble()),
    lines,
    position,
  );

  final picture = recorder.endRecording();
  final stamped = await picture.toImage(width, height);
  final pixels = await stamped.toByteData(format: ui.ImageByteFormat.rawRgba);
  picture.dispose();
  source.dispose();
  stamped.dispose();
  codec.dispose();

  // Encoding is slow, so it runs off the UI thread.
  return compute(_encodeJpeg, (pixels!.buffer, width, height, exif));
}

/// Draws the block of text on a photo of [size].
void paintStamp(
  Canvas canvas,
  Size size,
  List<String> lines,
  StampPosition position,
) {
  final fontSize = min(size.width, size.height) * 0.035;
  final padding = fontSize * 0.8;
  final width = size.width - padding * 2;
  final text = TextPainter(
    textDirection: ui.TextDirection.ltr,
    textAlign: switch (position) {
      StampPosition.topLeft || StampPosition.bottomLeft => TextAlign.left,
      StampPosition.topRight || StampPosition.bottomRight => TextAlign.right,
      StampPosition.center => TextAlign.center,
    },
    text: TextSpan(
      // No background: a dark edge keeps white text readable on light items.
      style: TextStyle(
        color: const Color(0xFFFFFFFF),
        fontSize: fontSize,
        shadows: [
          for (final offset in const [
            Offset(-1, -1),
            Offset(1, -1),
            Offset(-1, 1),
            Offset(1, 1),
          ])
            Shadow(
              color: const Color(0xFF000000),
              offset: offset * (fontSize * 0.05),
              blurRadius: fontSize * 0.08,
            ),
        ],
      ),
      children: [
        if (lines.first.isNotEmpty)
          TextSpan(
            text: '${lines.first}\n',
            style: TextStyle(
              fontSize: fontSize * 1.4,
              fontWeight: FontWeight.bold,
            ),
          ),
        TextSpan(text: lines.skip(1).join('\n')),
      ],
    ),
  )..layout(minWidth: width, maxWidth: width);

  final top = switch (position) {
    StampPosition.topLeft || StampPosition.topRight => padding,
    StampPosition.bottomLeft ||
    StampPosition.bottomRight => size.height - text.height - padding,
    StampPosition.center => (size.height - text.height) / 2,
  };
  text.paint(canvas, Offset(padding, top));
  text.dispose();
}

Uint8List _encodeJpeg((ByteBuffer, int, int, img.ExifData) args) {
  final (pixels, width, height, exif) = args;
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: pixels,
    numChannels: 4,
  )..exif = exif;
  return img.encodeJpg(image, quality: 90);
}
