import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'stamp_text.dart';

/// The text alone, as a transparent PNG to lay over a photo. It is as wide as
/// the photo and starts [top] pixels down, so only the text needs memory.
Future<({Uint8List png, int top})> renderStampOverlay(
  Size size,
  List<String> lines,
  StampPosition position,
) async {
  final (text, offset, fontSize) = _layout(size, lines, position);
  final margin = fontSize * 0.3; // Room for the dark edge.
  final top = max(0, (offset.dy - margin).floor());
  final bottom = min(
    size.height.toInt(),
    (offset.dy + text.height + margin).ceil(),
  );

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  text.paint(canvas, offset.translate(0, -top.toDouble()));
  text.dispose();
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), bottom - top);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return (png: png!.buffer.asUint8List(), top: top);
}

/// Draws the block of text on a photo of [size].
void paintStamp(
  Canvas canvas,
  Size size,
  List<String> lines,
  StampPosition position,
) {
  final (text, offset, _) = _layout(size, lines, position);
  text.paint(canvas, offset);
  text.dispose();
}

/// The laid out text, where it goes on the photo, and its font size.
(TextPainter, Offset, double) _layout(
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
  return (text, Offset(padding, top), fontSize);
}
