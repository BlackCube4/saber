import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/editor_clipboard.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

const _page = HasSize(Size(1000, 1400));

Stroke _stroke({required int pageIndex}) => Stroke(
  color: Colors.black,
  pressureEnabled: false,
  options: Pen.defaultOptions.copyWith(size: 3, isComplete: true),
  pageIndex: pageIndex,
  page: _page,
  toolId: ToolId.fountainPen,
)..addPoints(const [Offset(10, 10), Offset(50, 50), Offset(90, 10)]);

void main() {
  setUp(EditorClipboard.clear);

  group('The editor clipboard:', () {
    test('starts out empty', () {
      expect(EditorClipboard.isEmpty, isTrue);
      expect(EditorClipboard.hasContent.value, isFalse);
    });

    test('announces when it has something in it', () {
      EditorClipboard.write(strokes: [_stroke(pageIndex: 0)], images: []);
      expect(EditorClipboard.hasContent.value, isTrue);

      EditorClipboard.clear();
      expect(EditorClipboard.hasContent.value, isFalse);
    });

    test('moves what it holds onto the page it is pasted into', () {
      EditorClipboard.write(strokes: [_stroke(pageIndex: 0)], images: []);

      final pasted = EditorClipboard.read(
        pageIndex: 3,
        page: _page,
        nextImageId: () => 0,
      );

      expect(pasted.strokes, hasLength(1));
      expect(
        pasted.strokes.single.pageIndex,
        3,
        reason: 'pasting onto another page is how elements are moved',
      );
    });

    test('keeps its contents so the same thing can be pasted twice', () {
      EditorClipboard.write(strokes: [_stroke(pageIndex: 0)], images: []);

      final first = EditorClipboard.read(
        pageIndex: 1,
        page: _page,
        nextImageId: () => 0,
      );
      final second = EditorClipboard.read(
        pageIndex: 2,
        page: _page,
        nextImageId: () => 0,
      );

      expect(first.strokes.single, isNot(same(second.strokes.single)));
      expect(second.strokes.single.pageIndex, 2);
      expect(EditorClipboard.isEmpty, isFalse);
    });

    test('is unaffected by later changes to the original stroke', () {
      final original = _stroke(pageIndex: 0);
      EditorClipboard.write(strokes: [original], images: []);
      original.shift(const Offset(500, 500));

      final pasted = EditorClipboard.read(
        pageIndex: 0,
        page: _page,
        nextImageId: () => 0,
      ).strokes.single;

      expect(
        pasted.drawnPoints.first.dx,
        lessThan(100),
        reason: 'the clipboard took a copy when it was written to',
      );
    });
  });
}
