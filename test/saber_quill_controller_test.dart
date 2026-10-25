import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/editor/saber_quill_controller.dart';

SaberQuillController _controller(String text) {
  final controller = SaberQuillController.basic();
  controller.document.insert(0, text);
  return controller;
}

void main() {
  group('Adding a line higher up the page:', () {
    testWidgets('uses up a blank row, so the text below stays where it is', (
      tester,
    ) async {
      final controller = _controller('top\n\n\n\nbottom');
      final rowsBefore = controller.document.toPlainText().split('\n');
      final bottomRowBefore = rowsBefore.indexOf('bottom');

      // press Enter at the end of 'top'
      controller.replaceText(
        3,
        0,
        '\n',
        const TextSelection.collapsed(offset: 4),
      );
      await tester.pump();

      final after = controller.document.toPlainText().split('\n');
      expect(
        after.indexOf('bottom'),
        bottomRowBefore,
        reason: 'the text below should not be pushed down',
      );
    });

    testWidgets('pushes down once the blank rows are used up', (tester) async {
      final controller = _controller('top\nbottom');

      controller.replaceText(
        3,
        0,
        '\n',
        const TextSelection.collapsed(offset: 4),
      );
      await tester.pump();

      final after = controller.document.toPlainText().split('\n');
      expect(after.indexOf('bottom'), 2, reason: 'no gap left to use up');
    });
  });

  group('A line that wraps by itself:', () {
    /// Pretends a paragraph needs a second row once it passes 5
    /// characters, so the test doesn't depend on a real font.
    int measure(int row, String paragraph) => paragraph.length > 5 ? 2 : 1;

    testWidgets('uses up a blank row, so the text below stays put', (
      tester,
    ) async {
      final controller = _controller('abcde\n\n\n\nbottom')
        ..measureWrappedRows = measure;
      final lengthBefore = controller.document.length;

      // One more character makes the paragraph wrap.
      controller.replaceText(
        5,
        0,
        'f',
        const TextSelection.collapsed(offset: 6),
      );
      await tester.pump();

      expect(
        controller.document.length,
        lengthBefore,
        reason: 'a character came in and a blank row went out',
      );
      expect(controller.document.toPlainText(), startsWith('abcdef'));
    });

    testWidgets('gives the blank row back when the line fits again', (
      tester,
    ) async {
      final controller = _controller('abcdef\n\n\nbottom')
        ..measureWrappedRows = measure;
      final lengthBefore = controller.document.length;

      // Deleting takes it back under the threshold.
      controller.replaceText(
        5,
        1,
        '',
        const TextSelection.collapsed(offset: 5),
      );
      await tester.pump();

      expect(
        controller.document.length,
        lengthBefore,
        reason: 'a character went out and a blank row came back',
      );
    });

    testWidgets('lets the text below move when there is no gap left', (
      tester,
    ) async {
      final controller = _controller('abcde\nbottom')
        ..measureWrappedRows = measure;
      final lengthBefore = controller.document.length;

      controller.replaceText(
        5,
        0,
        'f',
        const TextSelection.collapsed(offset: 6),
      );
      await tester.pump();

      expect(
        controller.document.length,
        lengthBefore + 1,
        reason: 'nothing to set the wrap against, so it just grows',
      );
    });

    testWidgets('does nothing without a way to measure', (tester) async {
      final controller = _controller('abcde\n\n\n\nbottom');
      final lengthBefore = controller.document.length;

      controller.replaceText(
        5,
        0,
        'f',
        const TextSelection.collapsed(offset: 6),
      );
      await tester.pump();

      expect(controller.document.length, lengthBefore + 1);
    });
  });

  group('While the editor is handling a keystroke:', () {
    int measure(int row, String paragraph) => paragraph.length > 5 ? 2 : 1;

    /// The editor hands a change to the controller and keeps its own
    /// copy of the text it expects to see afterwards. If the controller
    /// changed anything else on the way, the two drift apart and the
    /// next keystroke is applied at the wrong place — which used to
    /// crash deep inside Quill.
    void expectsOnlyTheEditToHappen(
      SaberQuillController controller, {
      required int index,
      required int len,
      required String data,
    }) {
      final lengthBefore = controller.document.length;
      controller.replaceText(
        index,
        len,
        data,
        TextSelection.collapsed(offset: index + data.length),
      );
      expect(
        controller.document.length,
        lengthBefore + data.length - len,
        reason: 'the document may only hold what the editor just asked for',
      );
    }

    testWidgets('a line break changes nothing else yet', (tester) async {
      expectsOnlyTheEditToHappen(
        _controller('top\n\n\n\nbottom')..measureWrappedRows = measure,
        index: 3,
        len: 0,
        data: '\n',
      );
      await tester.pump();
    });

    testWidgets('a character that makes the line wrap does not either', (
      tester,
    ) async {
      expectsOnlyTheEditToHappen(
        _controller('abcde\n\n\n\nbottom')..measureWrappedRows = measure,
        index: 5,
        len: 0,
        data: 'f',
      );
      await tester.pump();
    });

    testWidgets('and neither does deleting one', (tester) async {
      expectsOnlyTheEditToHappen(
        _controller('abcdef\n\n\nbottom')..measureWrappedRows = measure,
        index: 5,
        len: 1,
        data: '',
      );
      await tester.pump();
    });
  });
}
