import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:sbn/canvas_background_pattern.dart';

void main() {
  const lineHeight = 40;
  const size = Size(1000, 1000);

  group('Typed text inset:', () {
    test('leaves exactly one cell free on the grid and dot patterns', () {
      for (final pattern in const [
        CanvasBackgroundPattern.grid,
        CanvasBackgroundPattern.dots,
      ]) {
        expect(
          InnerCanvas.quillPadding(pattern, lineHeight).left,
          lineHeight,
          reason:
              '$pattern repeats every line height, so a full line '
              'height leaves exactly one cell free',
        );
      }
    });

    test('starts past the margin line of the college patterns', () {
      double marginLineX(CanvasBackgroundPattern pattern) =>
          CanvasBackgroundPainter.getPatternElements(
            pattern: pattern,
            size: size,
            lineHeight: lineHeight,
          ).firstWhere((element) => element.secondaryColor).start.dx;

      final ltr = InnerCanvas.quillPadding(
        CanvasBackgroundPattern.collegeLtr,
        lineHeight,
      );
      expect(
        ltr.left,
        greaterThan(marginLineX(CanvasBackgroundPattern.collegeLtr)),
        reason: 'Text should start to the right of the margin line',
      );

      final rtl = InnerCanvas.quillPadding(
        CanvasBackgroundPattern.collegeRtl,
        lineHeight,
      );
      expect(
        size.width - rtl.right,
        lessThan(marginLineX(CanvasBackgroundPattern.collegeRtl)),
        reason: 'Text should end to the left of the mirrored margin line',
      );
    });

    test('leaves the other patterns as they were', () {
      for (final pattern in const [
        CanvasBackgroundPattern.none,
        CanvasBackgroundPattern.lined,
        CanvasBackgroundPattern.staffs,
        CanvasBackgroundPattern.tablature,
        CanvasBackgroundPattern.cornell,
      ]) {
        final padding = InnerCanvas.quillPadding(pattern, lineHeight);
        expect(padding.left, lineHeight * 0.5, reason: '$pattern');
        expect(padding.right, lineHeight * 0.5, reason: '$pattern');
      }
    });
  });
}
