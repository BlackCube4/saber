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

/// Paints [stroke] onto a surface twice the size of the page, so that
/// anything painted outside the page is still visible in the result.
Stroke _strokeRunningOffThePage(ToolId toolId) => Stroke(
  color: Colors.black,
  pressureEnabled: false,
  options: Pen.defaultOptions.copyWith(size: 8, isComplete: true),
  pageIndex: 0,
  page: const HasSize(_pageSize),
  toolId: toolId,
)..addPoints([for (var x = 20.0; x <= 180; x += 4) Offset(x, 50)]);

Future<ui.Image> _paintOnOversizedSurface(Stroke stroke) async {
  final recorder = ui.PictureRecorder();
  CanvasPainter(
    invert: false,
    strokes: [stroke],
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
  return recorder.endRecording().toImage(
    _pageSize.width.toInt() * 2,
    _pageSize.height.toInt() * 2,
  );
}

/// Whether anything was painted inside [area].
Future<bool> _anythingPaintedIn(ui.Image image, Rect area) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  for (var y = area.top.toInt(); y < area.bottom.toInt(); y++) {
    for (var x = area.left.toInt(); x < area.right.toInt(); x++) {
      final alpha = bytes!.getUint8((y * image.width + x) * 4 + 3);
      if (alpha > 0) return true;
    }
  }
  return false;
}

void main() {
  for (final toolId in const [ToolId.fountainPen, ToolId.highlighter]) {
    testWidgets('ink drawn past the edge is cut off at the page ($toolId)', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final image = await _paintOnOversizedSurface(
          _strokeRunningOffThePage(toolId),
        );
        addTearDown(image.dispose);

        expect(
          await _anythingPaintedIn(image, const Rect.fromLTRB(0, 0, 100, 100)),
          isTrue,
          reason: 'the part on the page is still drawn',
        );
        expect(
          await _anythingPaintedIn(
            image,
            const Rect.fromLTRB(100, 0, 200, 100),
          ),
          isFalse,
          reason: 'nothing may be drawn beyond the edge of the paper',
        );
      });
    });
  }
}
