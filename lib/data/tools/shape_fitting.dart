import 'dart:math';
import 'dart:ui';

/// Turns a hand-drawn stroke into a clean polygon.
///
/// The recognizer only tells us *which* shape was drawn. These functions
/// work out what the shape should look like from the stroke itself, so
/// that the result sits where the user drew it.
abstract class ShapeFitting {
  /// How many points a stroke is resampled to before looking for corners.
  static const _samples = 120;

  /// How far along the stroke the direction is compared, as a fraction of
  /// [_samples]. Too small and the jitter of a hand-drawn line looks like
  /// a corner, too large and nearby corners blur into one.
  static const _window = 6;

  /// A stroke is treated as closed if its ends are closer together than
  /// this fraction of its own length.
  static const _closedThreshold = 0.2;

  /// The corners of [points], in the order they were drawn, or null if
  /// the stroke has no clear corners.
  ///
  /// Looks for the places where the stroke changes direction sharply: the
  /// direction before and after each point is compared, and the points
  /// that turn more than [_minTurn] become corners. A circle has no such
  /// place — it turns gently all the way round — so this returns null for
  /// one, which is how a circle is told apart from a many-sided polygon.
  ///
  /// The returned polygon is closed when the stroke is, i.e. its last
  /// point equals its first.
  static List<Offset>? detectCorners(List<Offset> points) {
    if (points.length < 3) return null;

    final samples = resample(points, _samples);
    if (samples.length < _window * 2 + 1) return null;

    final closed = _isClosed(samples);
    final ring = closed ? samples.sublist(0, samples.length - 1) : samples;
    final n = ring.length;

    /// How sharply the stroke turns at [i], in radians.
    double turnAt(int i) {
      final before = ring[(i - _window + n) % n];
      final after = ring[(i + _window) % n];
      final incoming = ring[i] - before;
      final outgoing = after - ring[i];
      if (incoming.distance == 0 || outgoing.distance == 0) return 0;
      final angle =
          atan2(outgoing.dy, outgoing.dx) - atan2(incoming.dy, incoming.dx);
      return (angle + pi) % (2 * pi) - pi;
    }

    final turns = [for (var i = 0; i < n; i++) turnAt(i).abs()];

    // An open stroke always turns at its ends, whether that is a corner
    // or not, so those are not candidates.
    final candidates = <int>[];
    for (var i = closed ? 0 : _window; i < (closed ? n : n - _window); i++) {
      if (turns[i] < _minTurn) continue;
      var isLocalMax = true;
      for (var offset = -_window; offset <= _window; offset++) {
        if (offset == 0) continue;
        final j = closed ? (i + offset + n) % n : i + offset;
        if (j < 0 || j >= n) continue;
        if (turns[j] > turns[i] ||
            (turns[j] == turns[i] && j < i && offset < 0)) {
          isLocalMax = false;
          break;
        }
      }
      if (isLocalMax) candidates.add(i);
    }

    if (candidates.isEmpty) return null;
    if (candidates.length > _maxCorners) return null;

    final corners = [for (final i in candidates) ring[i]];
    if (!closed) {
      // The ends of an open stroke are vertices too.
      return [samples.first, ...corners, samples.last];
    }
    if (corners.length < 3) return null;
    return [...corners, corners.first];
  }

  /// More corners than this and the stroke is a scribble, not a polygon.
  static const _maxCorners = 12;

  /// The smallest turn that counts as a corner, in radians (30°).
  ///
  /// A regular polygon turns by 360°/n at each corner, so this accepts
  /// anything up to a twelve-sided one; past that a shape is better
  /// described as a circle anyway.
  static const _minTurn = 30 * pi / 180;

  /// How far [samples] stray from [polygon] on average, relative to the
  /// size of the shape.
  ///
  /// Used to reject a polygon that doesn't actually describe the stroke.
  static double fitError(List<Offset> samples, List<Offset> polygon) {
    if (samples.isEmpty || polygon.length < 2) return double.infinity;

    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final point in samples) {
      left = min(left, point.dx);
      top = min(top, point.dy);
      right = max(right, point.dx);
      bottom = max(bottom, point.dy);
    }
    final diagonal = Offset(right - left, bottom - top).distance;
    if (diagonal <= 0) return double.infinity;

    var total = 0.0;
    for (final point in samples) {
      var best = double.infinity;
      for (var i = 0; i < polygon.length - 1; i++) {
        best = min(best, _distanceToSegment(point, polygon[i], polygon[i + 1]));
      }
      total += best;
    }
    return total / samples.length / diagonal;
  }

  static double _distanceToSegment(Offset point, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.distanceSquared;
    if (lengthSquared == 0) return (point - a).distance;
    final t =
        (((point - a).dx * ab.dx + (point - a).dy * ab.dy) / lengthSquared)
            .clamp(0.0, 1.0);
    return (point - (a + ab * t)).distance;
  }

  static bool _isClosed(List<Offset> samples) {
    var length = 0.0;
    for (var i = 0; i < samples.length - 1; i++) {
      length += (samples[i + 1] - samples[i]).distance;
    }
    if (length == 0) return false;
    return (samples.last - samples.first).distance < length * _closedThreshold;
  }

  /// The shape [points] describes, or null if it isn't a clean shape.
  ///
  /// The decision is purely geometric, so it isn't limited to a fixed set
  /// of templates: anything with clear corners becomes a polygon with
  /// that many corners.
  ///
  /// [gridSize] is the distance between the page's grid lines, used to
  /// nudge nearly-aligned vertices onto it.
  static FittedShape? fit(List<Offset> points, {double? gridSize}) {
    if (points.length < 3) return null;

    final samples = resample(points, _samples);
    final closed = _isClosed(samples);

    final corners = detectCorners(points);
    if (corners != null) {
      final polygon = regularize(corners, gridSize: gridSize);
      if (fitError(samples, polygon) <= _maxPolygonError) {
        return FittedPolygon(polygon);
      }
    }

    if (!closed) {
      final line = regularize([
        samples.first,
        samples.last,
      ], gridSize: gridSize);
      if (fitError(samples, line) <= _maxLineError) {
        return FittedLine(line.first, line.last);
      }
      return null;
    }

    // A closed stroke without corners is a circle, as long as it stays
    // the same distance from its centre all the way round.
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final point in samples) {
      left = min(left, point.dx);
      top = min(top, point.dy);
      right = max(right, point.dx);
      bottom = max(bottom, point.dy);
    }
    final center = Offset((left + right) / 2, (top + bottom) / 2);
    final radius = (right - left + bottom - top) / 4;
    if (radius <= 0) return null;

    final deviation =
        samples
            .map((point) => ((point - center).distance - radius).abs())
            .reduce((a, b) => a + b) /
        samples.length /
        radius;
    if (deviation <= _maxCircleDeviation) return FittedCircle(center, radius);

    return null;
  }

  /// How far a stroke may stray from the fitted shape, relative to the
  /// size of the shape.
  static const _maxPolygonError = 0.04;
  static const _maxLineError = 0.03;
  static const _maxCircleDeviation = 0.12;

  /// Straightens [polygon].
  ///
  /// Segments that are nearly horizontal or vertical are made exactly
  /// horizontal or vertical, and vertices that are close to the page's
  /// grid are snapped onto it. Both nudges are applied together, so
  /// snapping to the grid can't undo a straightened segment: the vertices
  /// that share a coordinate are moved as one.
  ///
  /// [gridSize] is the distance between grid lines; pass null or zero to
  /// only straighten segments.
  static List<Offset> regularize(
    List<Offset> polygon, {
    required double? gridSize,
    double axisToleranceDegrees = 8,
    double gridTolerance = 0.3,
  }) {
    if (polygon.length < 2) return polygon;

    final closed = polygon.length > 2 && polygon.first == polygon.last;
    final vertices = closed ? polygon.sublist(0, polygon.length - 1) : polygon;
    final n = vertices.length;
    if (n < 2) return polygon;

    final xs = List.generate(n, (i) => vertices[i].dx);
    final ys = List.generate(n, (i) => vertices[i].dy);
    final xGroup = _DisjointSet(n);
    final yGroup = _DisjointSet(n);

    final tolerance = tan(axisToleranceDegrees * pi / 180);
    final lastSegment = closed ? n : n - 1;
    for (var i = 0; i < lastSegment; i++) {
      final j = (i + 1) % n;
      final dx = (vertices[j].dx - vertices[i].dx).abs();
      final dy = (vertices[j].dy - vertices[i].dy).abs();
      if (dy <= dx * tolerance) {
        yGroup.union(i, j); // nearly horizontal
      } else if (dx <= dy * tolerance) {
        xGroup.union(i, j); // nearly vertical
      }
    }

    _applyGroups(xs, xGroup, gridSize, gridTolerance);
    _applyGroups(ys, yGroup, gridSize, gridTolerance);

    final result = [for (var i = 0; i < n; i++) Offset(xs[i], ys[i])];
    return closed ? [...result, result.first] : result;
  }

  /// Averages each group's coordinate, then snaps it to the grid.
  static void _applyGroups(
    List<double> values,
    _DisjointSet groups,
    double? gridSize,
    double gridTolerance,
  ) {
    final members = <int, List<int>>{};
    for (var i = 0; i < values.length; i++) {
      members.putIfAbsent(groups.find(i), () => []).add(i);
    }
    for (final group in members.values) {
      var value =
          group.map((i) => values[i]).reduce((a, b) => a + b) / group.length;
      if (gridSize != null && gridSize > 0) {
        final nearest = (value / gridSize).roundToDouble() * gridSize;
        if ((value - nearest).abs() <= gridSize * gridTolerance) {
          value = nearest;
        }
      }
      for (final i in group) {
        values[i] = value;
      }
    }
  }

  /// Spreads [count] points evenly along the path through [points].
  static List<Offset> resample(List<Offset> points, int count) {
    if (points.length < 2 || count < 2) return points;

    final segments = [
      for (var i = 0; i < points.length - 1; i++)
        (points[i + 1] - points[i]).distance,
    ];
    final total = segments.fold<double>(0, (sum, it) => sum + it);
    if (total <= 0) return points;

    final step = total / (count - 1);
    final resampled = <Offset>[points.first];
    var segment = 0;
    var into = 0.0;
    for (var i = 1; i < count - 1; i++) {
      var remaining = step;
      while (remaining > 0 && segment < segments.length) {
        final left = segments[segment] - into;
        if (left > remaining) {
          into += remaining;
          remaining = 0;
        } else {
          remaining -= left;
          into = 0;
          segment++;
        }
      }
      if (segment >= segments.length) break;
      resampled.add(
        Offset.lerp(
          points[segment],
          points[segment + 1],
          segments[segment] == 0 ? 0 : into / segments[segment],
        )!,
      );
    }
    resampled.add(points.last);
    return resampled;
  }
}

/// Union-find over vertex indices, used to keep the vertices that share a
/// coordinate together while that coordinate is being moved.
class _DisjointSet {
  new(int size) : _parent = List.generate(size, (i) => i);

  final List<int> _parent;

  int find(int i) => _parent[i] == i ? i : _parent[i] = find(_parent[i]);

  void union(int a, int b) {
    final rootA = find(a), rootB = find(b);
    if (rootA != rootB) _parent[rootB] = rootA;
  }
}

/// A shape that [ShapeFitting.fit] recognized in a stroke.
sealed class FittedShape {
  const new();
}

/// A polygon with any number of corners, closed or open.
class FittedPolygon extends FittedShape {
  const new(this.vertices);

  /// The corners, in the order they were drawn. For a closed polygon the
  /// last vertex equals the first.
  final List<Offset> vertices;

  bool get isClosed => vertices.length > 2 && vertices.first == vertices.last;

  /// How many corners the polygon has.
  int get sides => isClosed ? vertices.length - 1 : vertices.length;
}

class FittedCircle extends FittedShape {
  const new(this.center, this.radius);

  final Offset center;
  final double radius;
}

class FittedLine extends FittedShape {
  const new(this.start, this.end);

  final Offset start, end;
}
