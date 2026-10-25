import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' hide EditorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  testWidgets('The text toolbar keeps the text field focused', (tester) async {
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

    tester.widget<Toolbar>(find.byType(Toolbar)).toggleTextEditing();
    await tester.pumpAndSettle();

    final quill = editorState.coreInfo.pages.first.quill;
    quill.controller.document.insert(0, 'hello');
    quill.controller.updateSelection(
      const TextSelection.collapsed(offset: 5),
      ChangeSource.local,
    );
    await tester.pumpAndSettle();

    expect(
      quill.focusNode.hasFocus,
      isTrue,
      reason: 'The text field should be focused while editing text',
    );

    final boldButton = find.byWidgetPredicate(
      (widget) =>
          widget is QuillToolbarToggleStyleButton &&
          widget.attribute == Attribute.bold,
    );
    expect(boldButton, findsOneWidget);
    await tester.tap(boldButton, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(
      quill.controller.getSelectionStyle().attributes,
      contains(Attribute.bold.key),
      reason: 'Tapping the button should turn bold on',
    );
    expect(
      quill.focusNode.hasFocus,
      isTrue,
      reason:
          'Tapping a formatting button should not move focus out of the '
          'text field, otherwise the cursor disappears and typing is lost',
    );
  });
}
