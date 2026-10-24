import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:sbn/canvas_background_pattern.dart';

class CanvasBackgroundPainter extends CustomPainter {
  const new({
    required this.invert,
    required this.backgroundColor,
    this.backgroundPattern = .none,
    required this.lineHeight,
    required this.lineThickness,
    this.primaryColor = defaultPrimaryColor,
    this.secondaryColor = defaultSecondaryColor,
    this.patternOpacity = 0.2,
    this.fillTopMargin = false,
    this.preview = false,
  });

  final bool invert;
  final Color backgroundColor;

  /// The pattern to use for the background. See [CanvasBackgroundPatterns].
  final CanvasBackgroundPattern backgroundPattern;

  /// The height between each line in the background pattern
  final int lineHeight;
  final int lineThickness;
  final Color primaryColor, secondaryColor;

  /// The colors the background pattern is drawn in when the user hasn't
  /// picked their own.
  ///
  /// These are deliberately fixed rather than taken from the theme: the
  /// page thumbnails and PDF exports are rendered with a theme of their
  /// own so that they look the same on every device, so a pattern that
  /// followed the theme would come out a different color there than in
  /// the editor.
  static const defaultPrimaryColor = Colors.blue;
  static const defaultSecondaryColor = Colors.red;

  /// How opaque the background pattern is drawn,
  /// ignored when [preview] is true.
  final double patternOpacity;

  /// Whether to also draw the pattern in the empty margin at the top of
  /// the page, instead of starting it two lines down.
  ///
  /// Has no effect on the staff, tablature and Cornell patterns, whose
  /// top area is part of the pattern itself.
  final bool fillTopMargin;

  /// Whether to draw the background pattern in a preview mode (more opaque).
  final bool preview;

  @override
  void paint(Canvas canvas, Size size) {
    final canvasRect = Offset.zero & size;
    final paint = Paint();

    paint.color = backgroundColor.withInversion(invert);
    canvas.drawRect(canvasRect, paint);

    if (backgroundPattern == CanvasBackgroundPattern.none) return;

    paint.strokeWidth = lineThickness.toDouble();

    if (backgroundPattern.requiresClipping) {
      canvas.save();
      canvas.clipRect(canvasRect);
    }

    // Draw the pattern opaquely into a transparency layer and fade that
    // layer as a whole, instead of drawing each line translucently.
    // Translucent lines blend twice wherever they cross, which makes the
    // intersections of e.g. the grid pattern visibly darker than the lines.
    final alpha = preview ? 0.5 : patternOpacity;
    canvas.saveLayer(
      canvasRect,
      Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
    );

    for (final element in getPatternElements(
      pattern: backgroundPattern,
      size: size,
      lineHeight: lineHeight,
      fillTopMargin: fillTopMargin,
    )) {
      // Inverted like every other color on the page. Without this, a
      // pattern color picked to show up in dark mode is painted as-is
      // onto the light page that thumbnails and PDF exports are drawn
      // on, where it can end up invisible.
      if (element.secondaryColor) {
        paint.color = secondaryColor.withValues(alpha: 1).withInversion(invert);
      } else {
        paint.color = primaryColor.withValues(alpha: 1).withInversion(invert);
      }

      if (element.isLine) {
        canvas.drawLine(element.start, element.end, paint);
      } else {
        canvas.drawCircle(element.start, paint.strokeWidth * 4 / 3, paint);
      }
    }

    canvas.restore(); // transparency layer

    if (backgroundPattern.requiresClipping) {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(CanvasBackgroundPainter oldDelegate) =>
      kDebugMode ||
      oldDelegate.invert != invert ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.backgroundPattern != backgroundPattern ||
      oldDelegate.lineHeight != lineHeight ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.patternOpacity != patternOpacity ||
      oldDelegate.fillTopMargin != fillTopMargin;

  static Iterable<PatternElement> getPatternElements({
    required CanvasBackgroundPattern pattern,
    required Size size,
    required int lineHeight,
    bool fillTopMargin = false,
  }) sync* {
    // Where the repeating part of the pattern starts. The page normally
    // keeps two line heights free at the top; fillTopMargin fills that
    // space with the pattern instead, without moving the existing lines.
    final double patternTop = fillTopMargin
        ? lineHeight.toDouble()
        : lineHeight * 2;

    switch (pattern) {
      case .none:
        return;
      case .collegeLtr:
      case .collegeRtl:
      case .lined:
        // horizontal lines
        for (double y = patternTop; y < size.height; y += lineHeight) {
          yield PatternElement(
            Offset(0, y),
            Offset(size.width, y),
            isLine: true,
          );
        }

        // vertical line
        if (pattern == .collegeLtr) {
          yield PatternElement(
            Offset(lineHeight * 2, 0),
            Offset(lineHeight * 2, size.height),
            isLine: true,
            secondaryColor: true,
          );
        } else if (pattern == .collegeRtl) {
          yield PatternElement(
            Offset(size.width - lineHeight * 2, 0),
            Offset(size.width - lineHeight * 2, size.height),
            isLine: true,
            secondaryColor: true,
          );
        }
      case .grid:
        for (double y = patternTop; y < size.height; y += lineHeight) {
          yield PatternElement(
            Offset(0, y),
            Offset(size.width, y),
            isLine: true,
          );
        }
        // When filling the top margin, the vertical lines run all the way
        // to the top edge, so the topmost row is a complete grid row.
        final verticalTop = fillTopMargin ? 0.0 : patternTop;
        for (double x = 0; x < size.width; x += lineHeight) {
          yield PatternElement(
            Offset(x, verticalTop),
            Offset(x, size.height),
            isLine: true,
          );
        }
      case .dots:
        for (double y = patternTop; y <= size.height; y += lineHeight) {
          for (double x = 0; x <= size.width; x += lineHeight) {
            yield PatternElement(Offset(x, y), Offset(x, y), isLine: false);
          }
        }
      case .staffs:
      case .tablature:
        final staffSpaces = pattern == .staffs ? 4 : 5;
        final staffHeight = lineHeight * staffSpaces;
        final staffSpacing = lineHeight * 3;

        for (
          double topOfStaff = staffSpacing.toDouble() - lineHeight;
          topOfStaff + staffHeight < size.height;
          topOfStaff += staffHeight + staffSpacing
        ) {
          // horizontal lines
          for (int line = 0; line < staffSpaces + 1; line++) {
            yield PatternElement(
              Offset(lineHeight.toDouble(), topOfStaff + lineHeight * line),
              Offset(size.width - lineHeight, topOfStaff + lineHeight * line),
              isLine: true,
            );
          }

          // vertical lines on either side
          yield PatternElement(
            Offset(lineHeight.toDouble(), topOfStaff),
            Offset(lineHeight.toDouble(), topOfStaff + staffHeight),
            isLine: true,
          );
          yield PatternElement(
            Offset(size.width - lineHeight, topOfStaff),
            Offset(size.width - lineHeight, topOfStaff + staffHeight),
            isLine: true,
          );
        }
      case .cornell:
        // half-width line for name field
        yield PatternElement(
          Offset(lineHeight.toDouble(), lineHeight * 2),
          Offset(size.width / 2 - lineHeight / 2, lineHeight * 2),
          isLine: true,
        );
        // half-width line for date field
        yield PatternElement(
          Offset(size.width / 2 + lineHeight / 2, lineHeight * 2),
          Offset(size.width - lineHeight, lineHeight * 2),
          isLine: true,
        );
        // full-width line for title field
        yield PatternElement(
          Offset(lineHeight.toDouble(), lineHeight * 3),
          Offset(size.width - lineHeight, lineHeight * 3),
          isLine: true,
        );

        // lines for main notes
        final left = size.width * 0.35; // 35% width reserved for cues column
        final bottom = size.height * 0.7; // 30% height reserved for summary
        for (double y = lineHeight * 5; y < bottom; y += lineHeight) {
          yield PatternElement(
            Offset(left, y),
            Offset(size.width - lineHeight, y),
            isLine: true,
          );
        }
    }
  }
}

class PatternElement {
  final Offset start, end;

  /// Whether this is a line or a dot
  final bool isLine;

  /// Whether this should use a secondary color
  final bool secondaryColor;

  const new(
    this.start,
    this.end, {
    this.isLine = true,
    this.secondaryColor = false,
  });
}
