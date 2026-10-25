import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' hide EditorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:saber/components/canvas/quill/table_block.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// The text field a table lends to the cell being written in.
///
/// Scoped to the cell: the editor has a text field of its own for the
/// note's name.
final _fieldInACell = find.descendant(
  of: find.byKey(TableBlock.cellKey(0, 0)),
  matching: find.byType(TextField),
);

void main() {
  testWidgets('Writing in a table leaves the caret in the table', (
    tester,
  ) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupMockPathProvider();
    setupMockPrinting();
    FlavorConfig.setup();
    await tester.runAsync(FileManager.init);

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.flathub.device,
          localizationsDelegates: const [
            GlobalCupertinoLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          home: Editor(),
        ),
      ),
    );
    final editorState = tester.state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);

    editorState.addTable();
    await tester.pumpAndSettle();

    final quill = editorState.coreInfo.pages.first.quill;
    final asInserted = quill.controller.document.toPlainText();
    expect(
      find.byKey(TableBlock.cellKey(0, 0)),
      findsOneWidget,
      reason: 'a table went in',
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();

    expect(
      quill.controller.document.toPlainText(),
      asInserted,
      reason:
          'tapping a table used to count as tapping an empty row below it, '
          'which padded the document out to reach that row',
    );
    expect(
      tester.widget<TextField>(_fieldInACell).focusNode?.hasFocus,
      isTrue,
      reason: 'the cell is what is being written in',
    );
    expect(
      quill.focusNode.hasPrimaryFocus,
      isFalse,
      reason: 'and the editor itself is not',
    );
    expect(
      tester.widget<QuillEditor>(find.byType(QuillEditor)).config.showCursor,
      isFalse,
      reason:
          'so the editor shows no caret of its own: the cell has one, and a '
          'second caret beside the table is what the editor used to blink',
    );

    await tester.enterText(_fieldInACell, 'Begriff');
    await tester.pumpAndSettle();
    expect(
      quill.controller.document.toPlainText(),
      asInserted,
      reason: 'what is typed in a cell stays in the cell',
    );
  });

  testWidgets('A table can be tapped twice without bringing the editor down', (
    tester,
  ) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupMockPathProvider();
    setupMockPrinting();
    FlavorConfig.setup();
    await tester.runAsync(FileManager.init);

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.flathub.device,
          localizationsDelegates: const [
            GlobalCupertinoLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          home: Editor(),
        ),
      ),
    );
    final editorState = tester.state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);

    editorState.addTable();
    await tester.pumpAndSettle();

    // Two taps in quick succession. The editor notes where it was
    // tapped on the way down and reads that back on a double tap; it
    // used to be left with nothing there, and went through a null.
    final cell = find.byKey(TableBlock.cellKey(0, 0));
    await tester.tap(cell);
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(cell);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.descendant(of: cell, matching: find.byType(TextField)),
      findsOneWidget,
      reason: 'and the cell is there to be written in',
    );
  });

  testWidgets('Backspace in a cell deletes in that cell', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupMockPathProvider();
    setupMockPrinting();
    FlavorConfig.setup();
    await tester.runAsync(FileManager.init);

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.flathub.device,
          localizationsDelegates: const [
            GlobalCupertinoLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          home: Editor(),
        ),
      ),
    );
    final editorState = tester.state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);

    editorState.addTable();
    await tester.pumpAndSettle();
    final quill = editorState.coreInfo.pages.first.quill;
    final asInserted = quill.controller.document.toPlainText();

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();
    await tester.enterText(_fieldInACell, 'abc');
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(_fieldInACell).controller!.text,
      'ab',
      reason:
          'the editor answers the keys of every text field inside it, and '
          'used to answer this one by putting the whole document in the cell',
    );
    expect(
      quill.controller.document.toPlainText(),
      asInserted,
      reason: 'and the document is none the wiser',
    );
  });
}
