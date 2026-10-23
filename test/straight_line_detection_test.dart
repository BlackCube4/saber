import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

Stroke _stroke(List<Offset> points) => Stroke(
  color: Colors.black,
  pressureEnabled: false,
  options: Pen.defaultOptions.copyWith(size: 3, isComplete: true),
  pageIndex: 0,
  page: const HasSize(Size(1000, 1400)),
  toolId: ToolId.fountainPen,
)..addPoints(points);

void main() {
  group('Straight line detection:', () {
    test('finds a line drawn in one quick motion', () {
      // Few enough points that the recognizer used to ignore the stroke
      // entirely, which left quickly drawn lines unstraightened.
      final drawn = [
        for (var i = 0; i < 20; i++) Offset(100 + i * 8, 100 + i * 0.3),
      ];
      expect(drawn, hasLength(lessThan(64)));
      expect(_stroke(drawn).isStraightLine(), isTrue);
    });

    test('leaves a curve alone', () {
      final arc = [
        for (var i = 0; i < 20; i++)
          Offset(100 + i * 4, 100 + sin(i / 19 * pi) * 25),
      ];
      expect(_stroke(arc).isStraightLine(), isFalse);
    });

    test('leaves a zigzag alone', () {
      final zigzag = [
        for (var i = 0; i < 30; i++)
          Offset(100 + i * 3, 100 + (i % 4 < 2 ? 0 : 18)),
      ];
      expect(_stroke(zigzag).isStraightLine(), isFalse);
    });
  });
}
