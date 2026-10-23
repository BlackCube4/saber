import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/tools/shape_fitting.dart';
import 'package:saber/data/tools/shape_pen.dart';

/// Points along the edges through [corners], with a little jitter so they
/// look like they were drawn by hand.
List<Offset> _draw(
  List<Offset> corners, {
  bool close = true,
  double jitter = 3,
  int seed = 11,
}) {
  final random = Random(seed);
  final path = close ? [...corners, corners.first] : corners;
  final points = <Offset>[];
  for (var i = 0; i < path.length - 1; i++) {
    final from = path[i], to = path[i + 1];
    final steps = max(6, ((to - from).distance / 8).round());
    for (var step = 0; step < steps; step++) {
      final fraction = step / steps;
      points.add(
        Offset(
          from.dx +
              (to.dx - from.dx) * fraction +
              (random.nextDouble() - .5) * jitter,
          from.dy +
              (to.dy - from.dy) * fraction +
              (random.nextDouble() - .5) * jitter,
        ),
      );
    }
  }
  points.add(path.last);
  return points;
}

/// The corners of a regular polygon with [sides] sides.
List<Offset> _regular(int sides, {double radius = 150, double rotation = 0}) =>
    [
      for (var i = 0; i < sides; i++)
        Offset(
          200 + radius * cos(rotation + 2 * pi * i / sides),
          200 + radius * sin(rotation + 2 * pi * i / sides),
        ),
    ];

void main() {
  group('What a stroke is recognized as:', () {
    for (final sides in [3, 4, 5, 6, 8]) {
      test('a $sides sided polygon becomes a $sides-gon', () {
        final shape = ShapeFitting.fit(_draw(_regular(sides)), gridSize: null);
        expect(shape, isA<FittedPolygon>());
        expect((shape! as FittedPolygon).sides, sides);
        expect((shape as FittedPolygon).isClosed, isTrue);
      });
    }

    test('a five pointed star becomes a five cornered polygon', () {
      final star = [
        for (final degrees in [90, 234, 18, 162, 306])
          Offset(
            200 + 150 * cos(degrees * pi / 180),
            200 - 150 * sin(degrees * pi / 180),
          ),
      ];
      final shape = ShapeFitting.fit(_draw(star), gridSize: null);
      expect(shape, isA<FittedPolygon>());
      expect((shape! as FittedPolygon).sides, 5);
    });

    test('a circle stays a circle', () {
      final shape = ShapeFitting.fit(
        _draw(_regular(60), jitter: 4),
        gridSize: null,
      );
      expect(shape, isA<FittedCircle>());
      final circle = shape! as FittedCircle;
      expect(circle.center.dx, closeTo(200, 6));
      expect(circle.center.dy, closeTo(200, 6));
      expect(circle.radius, closeTo(150, 10));
    });

    test('a straight stroke becomes a line between its ends', () {
      final drawn = _draw(const [
        Offset(50, 50),
        Offset(350, 62),
      ], close: false);
      final shape = ShapeFitting.fit(drawn, gridSize: null);
      expect(shape, isA<FittedLine>());
      final line = shape! as FittedLine;
      expect((line.start - drawn.first).distance, lessThan(10));
      expect((line.end - drawn.last).distance, lessThan(10));
    });

    test('an open stroke with a corner keeps its ends', () {
      final shape = ShapeFitting.fit(
        _draw(const [
          Offset(50, 50),
          Offset(50, 300),
          Offset(300, 300),
        ], close: false),
        gridSize: null,
      );
      expect(shape, isA<FittedPolygon>());
      final polygon = shape! as FittedPolygon;
      expect(polygon.isClosed, isFalse);
      expect(polygon.sides, 3);
    });

    test('an arc is left as it was drawn', () {
      final arc = [
        for (var i = 0; i <= 20; i++)
          Offset(200 + 150 * cos(pi * i / 20), 200 - 150 * sin(pi * i / 20)),
      ];
      expect(
        ShapeFitting.fit(_draw(arc, close: false, jitter: 2), gridSize: null),
        isNull,
      );
    });

    test('a scribble is left as it was drawn', () {
      final scribble = [
        for (var i = 0; i < 160; i++)
          Offset(60 + i * 1.8 + sin(i / 2) * 40, 200 + cos(i / 1.3) * 70),
      ];
      expect(ShapeFitting.fit(scribble, gridSize: null), isNull);
    });
  });

  group('Straightening:', () {
    test('a nearly horizontal edge becomes exactly horizontal', () {
      final polygon = ShapeFitting.regularize(const [
        Offset(0, 100),
        Offset(300, 104),
        Offset(150, 0),
        Offset(0, 100),
      ], gridSize: null);
      expect(polygon[0].dy, polygon[1].dy, reason: 'the base should be level');
    });

    test('a vertex close to the grid snaps onto it', () {
      final polygon = ShapeFitting.regularize(const [
        Offset(38, 81),
        Offset(242, 81),
        Offset(140, 2),
      ], gridSize: 40);
      expect(polygon[0].dx, 40);
      expect(polygon[0].dy, 80);
      expect(polygon[1].dx, 240);
    });

    test('a vertex far from the grid is left alone', () {
      final polygon = ShapeFitting.regularize(const [
        Offset(20, 100),
        Offset(220, 100),
        Offset(120, 0),
      ], gridSize: 40);
      expect(polygon[0].dx, 20, reason: 'halfway between grid lines');
    });

    test('snapping to the grid keeps an edge level', () {
      final polygon = ShapeFitting.regularize(const [
        Offset(38, 79),
        Offset(242, 83),
        Offset(140, 2),
      ], gridSize: 40);
      expect(polygon[0].dy, polygon[1].dy);
      expect(polygon[0].dy, 80, reason: 'and on the grid');
    });
  });

  group('Drawing the fitted shape:', () {
    test('edges get points close enough together', () {
      const strokeSize = 6.0;
      final polygon = ShapePen.densifyPolygon(const [
        Offset.zero,
        Offset(300, 0),
        Offset(150, 260),
        Offset.zero,
      ], strokeSize: strokeSize);

      expect(polygon.first, Offset.zero);
      expect(polygon.last, Offset.zero);
      for (var i = 0; i < polygon.length - 1; i++) {
        expect(
          (polygon[i + 1] - polygon[i]).distance,
          lessThanOrEqualTo(strokeSize * 2 + 0.001),
          reason: 'far apart points make the stroke taper away to nothing',
        );
      }
    });
  });
}
