import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:logging/logging.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/shape_fitting.dart';
import 'package:saber/i18n/strings.g.dart';

class ShapePen extends Pen {
  new()
    : super(
        name: t.editor.pens.shapePen,
        sizeMin: 1,
        sizeMax: 25,
        sizeStep: 1,
        icon: shapePenIcon,
        options: stows.lastShapePenOptions.value,
        pressureEnabled: false,
        color: Color(stows.lastShapePenColor.value),
        toolId: .shapePen,
      );

  static final log = Logger('ShapePen');

  static const shapePenIcon = FontAwesomeIcons.shapes;

  /// The shape that would be drawn if the user lifted the pen now, used
  /// for the live preview.
  static FittedShape? fittedShape;

  /// The distance between the page's grid lines, so that shapes can snap
  /// to it. Set by the editor when a stroke starts.
  static double? gridSize;

  void _fitShape() {
    final stroke = Pen.currentStroke;
    fittedShape = stroke == null
        ? null
        : ShapeFitting.fit(stroke.drawnPoints, gridSize: gridSize);
  }

  static Timer? _detectShapeDebouncer;
  static var debounceDuration = getDebounceFromPref();
  static Duration getDebounceFromPref() {
    assert(stows.shapeRecognitionDelay.loaded);
    final ms = stows.shapeRecognitionDelay.value;
    if (ms < 0) {
      return const Duration(hours: 1);
    } else {
      return Duration(milliseconds: ms);
    }
  }

  @override
  void onDragUpdate(Offset position, double? pressure) {
    super.onDragUpdate(position, pressure);

    final isPreviewEnabled = debounceDuration < const Duration(hours: 1);
    final isTimerActive = _detectShapeDebouncer?.isActive ?? false;
    if (isPreviewEnabled && !isTimerActive) {
      _detectShapeDebouncer = Timer(debounceDuration, _fitShape);
    }
  }

  @override
  Stroke? onDragEnd() {
    _detectShapeDebouncer?.cancel();
    _detectShapeDebouncer = null;
    _fitShape();

    final rawStroke = super.onDragEnd();
    if (rawStroke == null) return null;
    assert(rawStroke.options.isComplete == true);

    final shape = fittedShape;
    fittedShape = null;

    switch (shape) {
      case null:
        log.info('No shape fitted, keeping the stroke as drawn');
        return rawStroke;
      case FittedCircle(:final center, :final radius):
        log.info('Fitted a circle: c=$center, r=$radius');
        return CircleStroke(
          color: color,
          pressureEnabled: pressureEnabled,
          options: rawStroke.options,
          pageIndex: rawStroke.pageIndex,
          page: rawStroke.page,
          toolId: toolId,
          radius: radius,
          center: center,
        );
      case FittedLine(:final start, :final end):
        log.info('Fitted a line');
        return _strokeLike(
          rawStroke,
          densifyPolygon([start, end], strokeSize: rawStroke.options.size),
        );
      case FittedPolygon(:final vertices, :final sides):
        log.info('Fitted a $sides-gon');
        return _strokeLike(
          rawStroke,
          densifyPolygon(vertices, strokeSize: rawStroke.options.size),
        );
    }
  }

  /// A new stroke with the same look as [like], through [points].
  Stroke _strokeLike(Stroke like, List<Offset> points) => Stroke(
    color: color,
    pressureEnabled: pressureEnabled,
    options: like.options
      ..start.taperEnabled = false
      ..end.taperEnabled = false,
    pageIndex: like.pageIndex,
    page: like.page,
    toolId: toolId,
  )..addPoints(points);

  /// Samples points along the edges of [polygon].
  ///
  /// A stroke built from a handful of far-apart points is drawn with a
  /// degenerate width: one edge tapers away to nothing instead of being
  /// drawn at full thickness. Points no further apart than about twice
  /// the stroke's width avoid that.
  ///
  /// The number of points per edge is capped so that a shape drawn across
  /// a whole page doesn't end up with thousands of them.
  @visibleForTesting
  static List<Offset> densifyPolygon(
    List<Offset> polygon, {
    required double strokeSize,
  }) {
    if (polygon.length < 2) return polygon;

    final spacing = max(strokeSize * 2, 1.0);
    final densified = <Offset>[];
    for (var i = 0; i < polygon.length - 1; i++) {
      final from = polygon[i];
      final to = polygon[i + 1];
      final steps = ((to - from).distance / spacing).ceil().clamp(1, 64);
      for (var step = 0; step < steps; step++) {
        densified.add(Offset.lerp(from, to, step / steps)!);
      }
    }
    densified.add(polygon.last);
    return densified;
  }
}
