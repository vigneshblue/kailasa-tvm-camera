import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

/// Draws [lines] in a dark band at the bottom of [photo] and returns a JPEG.
Future<Uint8List> stampPhoto(Uint8List photo, List<String> lines) async {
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
      style: TextStyle(color: const Color(0xFFFFFFFF), fontSize: fontSize),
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
  canvas.drawRect(
    Rect.fromLTRB(0, top, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0x99000000),
  );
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
  return compute(_encodeJpeg, (pixels!.buffer, width, height));
}

Uint8List _encodeJpeg((ByteBuffer, int, int) args) {
  final (pixels, width, height) = args;
  return img.encodeJpg(
    img.Image.fromBytes(
      width: width,
      height: height,
      bytes: pixels,
      numChannels: 4,
    ),
    quality: 90,
  );
}
