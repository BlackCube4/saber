import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/tab_embed.dart';
import 'package:saber/data/editor/saber_quill_controller.dart';

/// The tab stops in the document, in order.
List<Embed> _tabsIn(Document document) => document.root.children
    .whereType<Line>()
    .expand((line) => line.children)
    .whereType<Embed>()
    .where((embed) => embed.value.type == TabEmbed.kType)
    .toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Pressing tab:', () {
    test('puts a tab stop in where the caret is', () {
      final controller = SaberQuillController.basic();
      controller.document.insert(0, 'abcd');
      controller.updateSelection(
        const TextSelection.collapsed(offset: 2),
        ChangeSource.local,
      );

      final result = handleTabKey(
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.tab,
          logicalKey: LogicalKeyboardKey.tab,
          timeStamp: Duration.zero,
        ),
        controller,
      );

      expect(result, KeyEventResult.handled);
      expect(_tabsIn(controller.document), hasLength(1));
      expect(
        controller.selection.baseOffset,
        3,
        reason: 'the caret ends up after the gap',
      );
    });

    test('leaves other keys to the editor', () {
      final controller = SaberQuillController.basic();
      final result = handleTabKey(
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.keyA,
          logicalKey: LogicalKeyboardKey.keyA,
          timeStamp: Duration.zero,
        ),
        controller,
      );

      expect(result, isNull);
      expect(_tabsIn(controller.document), isEmpty);
    });

    test('does nothing on the key coming back up', () {
      final controller = SaberQuillController.basic();
      final result = handleTabKey(
        const KeyUpEvent(
          physicalKey: PhysicalKeyboardKey.tab,
          logicalKey: LogicalKeyboardKey.tab,
          timeStamp: Duration.zero,
        ),
        controller,
      );

      expect(result, isNull, reason: 'otherwise each press counts twice');
      expect(_tabsIn(controller.document), isEmpty);
    });
  });

  testWidgets('the editor hands tab over instead of typing a space', (
    tester,
  ) async {
    final controller = SaberQuillController.basic();
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuillEditor(
            controller: controller,
            focusNode: focusNode,
            scrollController: ScrollController(),
            config: QuillEditorConfig(
              embedBuilders: const [TabEmbedBuilder(lineHeight: 40)],
              // ignore: experimental_member_use
              onKeyPressed: (event, node) => handleTabKey(event, controller),
            ),
          ),
        ),
      ),
    );
    focusNode.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    expect(
      _tabsIn(controller.document),
      hasLength(1),
      reason: 'the editor used to eat tab and type whitespace instead',
    );
    expect(controller.document.toPlainText(), isNot(contains(' ')));
  });
}
