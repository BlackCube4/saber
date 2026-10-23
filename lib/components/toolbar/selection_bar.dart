import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/data/editor/editor_clipboard.dart';
import 'package:saber/i18n/strings.g.dart';

class SelectionBar extends StatelessWidget {
  final VoidCallback duplicateSelection;
  final VoidCallback cutSelection;
  final VoidCallback pasteClipboard;
  final VoidCallback deleteSelection;

  const new({
    super.key,
    required this.duplicateSelection,
    required this.cutSelection,
    required this.pasteClipboard,
    required this.deleteSelection,
  });

  static ButtonStyle _style(BuildContext context) => TextButton.styleFrom(
    foregroundColor: ColorScheme.of(context).secondary,
    backgroundColor: Colors.transparent,
    shape: const CircleBorder(),
  );

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: .center,
      children: [
        IconButton(
          onPressed: duplicateSelection,
          style: _style(context),
          tooltip: t.editor.selectionBar.duplicate,
          icon: const AdaptiveIcon(
            icon: Icons.content_copy,
            cupertinoIcon: CupertinoIcons.doc_on_clipboard,
          ),
        ),
        IconButton(
          onPressed: cutSelection,
          style: _style(context),
          tooltip: t.editor.selectionBar.cut,
          icon: const AdaptiveIcon(
            icon: Icons.content_cut,
            cupertinoIcon: CupertinoIcons.scissors,
          ),
        ),
        ValueListenableBuilder(
          valueListenable: EditorClipboard.hasContent,
          builder: (context, hasContent, _) => IconButton(
            onPressed: hasContent ? pasteClipboard : null,
            style: _style(context),
            tooltip: t.editor.selectionBar.paste,
            icon: const AdaptiveIcon(
              icon: Icons.content_paste,
              cupertinoIcon: CupertinoIcons.doc_on_clipboard_fill,
            ),
          ),
        ),
        IconButton(
          onPressed: deleteSelection,
          style: _style(context),
          tooltip: t.editor.selectionBar.delete,
          icon: const AdaptiveIcon(
            icon: Icons.delete,
            cupertinoIcon: CupertinoIcons.delete,
          ),
        ),
      ],
    );
  }
}
