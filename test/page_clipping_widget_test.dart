import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_canvas_painter.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

const _page = Size(100, 100);
const _surface = Size(200, 200);
const _surfaceColor = Color(0xFF00FF00);

/// A stroke that starts on the page and carries on well past its edge.
Stroke _strokeRunningOffThePage(ToolId toolId) => Stroke(
  color: Colors.black,
  pressureEnabled: false,
  options: Pen.defaultOptions.copyWith(size: 10, isComplete: true),
  pageIndex: 0,
  page: const HasSize(_page),
  toolId: toolId,
)..addPoints([for (var x = 20.0; x <= 180; x += 4) Offset(x, 50)]);

/// Puts the page in the top left of a surface twice its size, so that
/// anything escaping the page lands somewhere visible. This goes
/// through the real render pipeline, layers and all, which painting
/// onto a recorder by hand does not.
Widget _pageOnALargerSurface(GlobalKey boundary, Stroke stroke) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: boundary,
        child: ColoredBox(
          color: _surfaceColor,
          child: SizedBox.fromSize(
            size: _surface,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: _page.width,
                  height: _page.height,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      foregroundPainter: CanvasPainter(
                        invert: false,
                        strokes: [stroke],
                        laserStrokes: const [],
                        currentStroke: null,
                        currentSelection: null,
                        primaryColor: Colors.blue,
                        page: EditorPage(size: _page),
                        showPageIndicator: false,
                        pageIndex: 0,
                        totalPages: 1,
                        currentScale: 1,
                        defaultTextStyle: const TextStyle(),
                      ),
                      child: SizedBox.fromSize(size: _page),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

/// Whether anything was painted where the page isn't.
Future<bool> _anythingOutsideThePage(ui.Image image) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (x < _page.width && y < _page.height) continue;
      final i = (y * image.width + x) * 4;
      final untouched =
          bytes!.getUint8(i) == 0 &&
          bytes.getUint8(i + 1) == 255 &&
          bytes.getUint8(i + 2) == 0;
      if (!untouched) return true;
    }
  }
  return false;
}

void main() {
  for (final toolId in const [ToolId.fountainPen, ToolId.highlighter]) {
    testWidgets('a page paints nothing outside itself ($toolId)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final boundary = GlobalKey();
      await tester.pumpWidget(
        _pageOnALargerSurface(boundary, _strokeRunningOffThePage(toolId)),
      );

      // Rasterizing needs the real event loop, not the fake one that
      // testWidgets runs in.
      late final bool anythingOutside;
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        anythingOutside = await _anythingOutsideThePage(image);
        image.dispose();
      });

      expect(
        anythingOutside,
        isFalse,
        reason: 'the page may not paint beyond its own bounds',
      );
    });
  }
}
