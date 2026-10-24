import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:sbn/canvas_background_pattern.dart';

const _size = Size(100, 100);

/// Paints a grid in [primaryColor] and reports how light the page and
/// the pattern ended up, from 0 (black) to 1 (white).
Future<({double page, double pattern})> _paint({
  required bool invert,
  required Color primaryColor,
}) async {
  final recorder = ui.PictureRecorder();
  CanvasBackgroundPainter(
    invert: invert,
    backgroundColor: Colors.white,
    backgroundPattern: CanvasBackgroundPattern.grid,
    lineHeight: 20,
    lineThickness: 1,
    primaryColor: primaryColor,
    secondaryColor: primaryColor,
    // Full strength, so the two colors don't blend into each other.
    patternOpacity: 1,
    fillTopMargin: false,
  ).paint(Canvas(recorder), _size);

  final image = await recorder.endRecording().toImage(
    _size.width.toInt(),
    _size.height.toInt(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();

  // The page covers the most pixels; the pattern is whatever sits
  // furthest from it.
  final counts = <double, int>{};
  for (var i = 0; i < bytes!.lengthInBytes; i += 4) {
    final lightness =
        (bytes.getUint8(i) + bytes.getUint8(i + 1) + bytes.getUint8(i + 2)) /
        (3 * 255);
    counts.update(lightness, (n) => n + 1, ifAbsent: () => 1);
  }
  final page = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  final pattern = counts.keys.reduce(
    (a, b) => (a - page).abs() >= (b - page).abs() ? a : b,
  );
  return (page: page, pattern: pattern);
}

void main() {
  group('The background pattern against an inverted page:', () {
    testWidgets('a dark pattern color turns light with the page', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final upright = await _paint(invert: false, primaryColor: Colors.black);
        expect(upright.page, greaterThan(0.9), reason: 'a white page');
        expect(
          upright.pattern,
          lessThan(upright.page - 0.2),
          reason: 'dark lines on a light page',
        );

        final inverted = await _paint(invert: true, primaryColor: Colors.black);
        expect(inverted.page, lessThan(0.1), reason: 'the page went dark');
        expect(
          inverted.pattern,
          greaterThan(inverted.page + 0.2),
          reason: 'so the lines have to go light, or they disappear',
        );
      });
    });

    testWidgets('one stored color works both ways round', (tester) async {
      await tester.runAsync(() async {
        for (final color in const [Colors.black, Colors.blue, Colors.red]) {
          for (final invert in const [false, true]) {
            final painted = await _paint(invert: invert, primaryColor: color);
            expect(
              (painted.pattern - painted.page).abs(),
              greaterThan(0.2),
              reason: '$color has to stay visible with invert: $invert',
            );
          }
        }
      });
    });
  });
}
