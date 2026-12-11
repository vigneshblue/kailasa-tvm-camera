import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

/// Writes [lines] at the bottom of [photo] and returns a JPEG carrying [exif].
Future<Uint8List> stampPhoto(
  Uint8List photo,
  List<String> lines,
  img.ExifData exif,
) async {
  // The codec applies the camera's rotation tag.
  final codec = await ui.instantiateImageCodec(photo);
  final source = (await codec.getNextFrame()).image;
  final width = source.width;
  final height = source.height;

  final fontSize = min(width, height) * 0.035;
  final padding = fontSize * 0.8;
  final text = TextPainter(
    textDirection: ui.TextDirection.ltr,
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
        TextSpan(
          text: lines.first,
          style: TextStyle(
            fontSize: fontSize * 1.4,
            fontWeight: FontWeight.bold,
          ),
        ),
        for (final line in lines.skip(1)) TextSpan(text: '\n$line'),
      ],
    ),
  )..layout(maxWidth: width - padding * 2);

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImage(source, Offset.zero, Paint());
  final top = height - text.height - padding * 2;
  text.paint(canvas, Offset(padding, top + padding));

  final picture = recorder.endRecording();
  final stamped = await picture.toImage(width, height);
  final pixels = await stamped.toByteData(format: ui.ImageByteFormat.rawRgba);
  text.dispose();
  picture.dispose();
  source.dispose();
  stamped.dispose();
  codec.dispose();

  // Encoding is slow, so it runs off the UI thread.
  return compute(_encodeJpeg, (pixels!.buffer, width, height, exif));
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
