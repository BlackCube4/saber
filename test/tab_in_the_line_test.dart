import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/tab_embed.dart';

/// The first and last rows of the image that have any ink in them.
({int top, int bottom}) _inkRows(ui.Image image, ByteData bytes) {
  var top = -1;
  var bottom = -1;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (bytes.getUint8((y * image.width + x) * 4 + 3) < 8) continue;
      if (top < 0) top = y;
      bottom = y;
      break;
    }
  }
  return (top: top, bottom: bottom);
}

/// Draws a line of writing, with a tab stop in it or without, and says
/// how tall the line came out and where the writing landed in it.
Future<({double height, int inkTop, int inkBottom})> _drawALine(
  WidgetTester tester, {
  required double cell,
  required bool withATab,
}) async {
  final key = GlobalKey();
  final builder = TabEmbedBuilder(lineHeight: cell.toInt());

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  inherit: false,
                  fontSize: cell * 0.7,
                  height: 1 / 0.7,
                  color: Colors.black,
                ),
                children: [
                  const TextSpan(text: 'vor'),
                  if (withATab) builder.buildWidgetSpan(builder.gap(cell)),
                  const TextSpan(text: 'nach'),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final height = box.size.height;
  late final ({int top, int bottom}) ink;
  await tester.runAsync(() async {
    final image = await box.toImage();
    ink = _inkRows(image, (await image.toByteData())!);
  });
  return (height: height, inkTop: ink.top, inkBottom: ink.bottom);
}

void main() {
  testWidgets('a tab stop leaves the writing where it was', (tester) async {
    // A tab stop is room in a line, not something standing in it.
    // Given a height of its own, it counted as something to make room
    // for: the line grew by three pixels and the writing in it
    // dropped by the same, on every line that had a tab in it.
    for (final cell in const [40.0, 60.0]) {
      final without = await _drawALine(tester, cell: cell, withATab: false);
      final with_ = await _drawALine(tester, cell: cell, withATab: true);

      expect(
        without.height,
        closeTo(cell, 0.5),
        reason: 'a line of writing is one cell of the grid tall, at $cell',
      );
      expect(
        with_.height,
        without.height,
        reason: 'and a tab stop in it changes nothing about that, at $cell',
      );
      expect(
        [with_.inkTop, with_.inkBottom],
        [without.inkTop, without.inkBottom],
        reason: 'nor does it move the writing, at $cell',
      );
    }
  });
}
