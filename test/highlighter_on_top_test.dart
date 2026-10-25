import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_canvas_painter.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

const _pageSize = Size(100, 100);

/// Black, because that is what a highlighter has to cope with: the
/// blend mode this used to use kept whatever was darker, so over black
/// ink the highlighter simply never appeared.
const _inkColor = Color(0xFF000000);

Stroke _stroke({
  required ToolId toolId,
  required Color color,
  required List<Offset> points,
}) => Stroke(
  color: color,
  pressureEnabled: false,
  options: Pen.defaultOptions.copyWith(size: 12, isComplete: true),
  pageIndex: 0,
  page: const HasSize(_pageSize),
  toolId: toolId,
)..addPoints(points);

/// The color at [at] once [strokes] have been painted, in the order
/// given.
Future<Color> _colorAt(Offset at, List<Stroke> strokes) async {
  final recorder = ui.PictureRecorder();
  CanvasPainter(
    invert: false,
    strokes: strokes,
    laserStrokes: const [],
    currentStroke: null,
    currentSelection: null,
    primaryColor: Colors.blue,
    page: EditorPage(size: _pageSize),
    showPageIndicator: false,
    pageIndex: 0,
    totalPages: 1,
    currentScale: 1,
    defaultTextStyle: const TextStyle(),
  ).paint(Canvas(recorder), _pageSize);

  final image = await recorder.endRecording().toImage(100, 100);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();

  final i = (at.dy.toInt() * 100 + at.dx.toInt()) * 4;
  return Color.fromARGB(
    bytes!.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

void main() {
  testWidgets('a highlighter lies over ink, not under it', (tester) async {
    await tester.runAsync(() async {
      final ink = _stroke(
        toolId: ToolId.fountainPen,
        color: _inkColor,
        points: [for (var x = 20.0; x <= 80; x += 2) Offset(x, 50)],
      );
      final highlight = _stroke(
        toolId: ToolId.highlighter,
        color: Colors.red,
        points: [for (var y = 20.0; y <= 80; y += 2) Offset(50, y)],
      );

      // Where the two cross, drawn in the order the user made them.
      final crossing = await _colorAt(const Offset(50, 50), [ink, highlight]);

      expect(
        crossing,
        isNot(_inkColor),
        reason: 'the ink alone would mean the highlighter went underneath',
      );
      expect(
        crossing.r,
        greaterThan(_inkColor.r),
        reason: 'the highlighter has to tint what it covers',
      );
    });
  });

  testWidgets('and still does when it was drawn first', (tester) async {
    await tester.runAsync(() async {
      final ink = _stroke(
        toolId: ToolId.fountainPen,
        color: _inkColor,
        points: [for (var x = 20.0; x <= 80; x += 2) Offset(x, 50)],
      );
      final highlight = _stroke(
        toolId: ToolId.highlighter,
        color: Colors.red,
        points: [for (var y = 20.0; y <= 80; y += 2) Offset(50, y)],
      );

      final crossing = await _colorAt(const Offset(50, 50), [highlight, ink]);

      expect(
        crossing.r,
        greaterThan(_inkColor.r),
        reason: 'highlighters are a group on top, whenever they were drawn',
      );
    });
  });

  testWidgets('two strokes of one color do not darken where they overlap', (
    tester,
  ) async {
    await tester.runAsync(() async {
      List<Stroke> highlights(int count) => [
        for (var i = 0; i < count; i++)
          _stroke(
            toolId: ToolId.highlighter,
            color: Colors.red,
            points: [for (var y = 20.0; y <= 80; y += 2) Offset(50, y)],
          ),
      ];

      // This is what the layer per color is for: without it, laying a
      // highlighter over itself would build up.
      expect(
        await _colorAt(const Offset(50, 50), highlights(3)),
        await _colorAt(const Offset(50, 50), highlights(1)),
      );
    });
  });
}
