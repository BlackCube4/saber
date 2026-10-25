import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:saber/components/canvas/quill/table_block.dart';
import 'package:saber/components/canvas/quill/table_data.dart';

/// A table standing on its own line of a page's text.
///
/// It is a line of the document rather than something floating over
/// the page, so it moves with the text around it, and the lines below
/// it stay below it.
class TableEmbed extends Embeddable {
  new(TableData data) : super(kType, data.json);

  static const kType = 'table';

  /// Whether [value] is one of these.
  static bool isOne(Object? value) => value is Map && value.containsKey(kType);
}

/// Puts a table in at the caret, on a line of its own.
///
/// A line can hold a table or text, not both, so a line with anything
/// on it gets a new one below it first; the line after the table is
/// left for writing on.
void insertTable(QuillController controller, {required int roomInCells}) {
  final at = controller.selection.isValid
      ? controller.selection.start
      : controller.document.length - 1;

  final line = controller.document.querySegmentLeafNode(at).line;
  final startsItsOwnLine = (line?.offset ?? 0) == at;
  final before = startsItsOwnLine ? '' : '\n';

  final widths = TableData.columnWidthsWithin(
    roomInCells,
    columns: TableData.defaultColumns,
  );
  final table = TableData.sized(
    columns: widths.length,
    rows: TableData.defaultRows,
    columnWidth: widths.first,
  );

  var offset = at;
  if (before.isNotEmpty) {
    controller.replaceText(
      offset,
      0,
      before,
      TextSelection.collapsed(offset: offset + 1),
    );
    offset += 1;
  }
  controller
    ..replaceText(
      offset,
      0,
      TableEmbed(table),
      TextSelection.collapsed(offset: offset + 1),
    )
    // Somewhere to go on writing underneath it.
    ..replaceText(
      offset + 1,
      0,
      '\n',
      TextSelection.collapsed(offset: offset + 2),
    );
}

/// The table on [row] of [document], or null if that line holds
/// anything else.
TableData? tableOnRow(Document document, int row) {
  final lines = document.root.children;
  if (row < 0 || row >= lines.length) return null;
  final line = lines.elementAt(row);
  if (line is! Line || line.childCount != 1) return null;

  final child = line.children.single;
  if (child is! Embed || child.value.type != TableEmbed.kType) return null;
  final data = child.value.data;
  return data is Map<String, dynamic> ? TableData(data) : null;
}

/// Draws a [TableEmbed] as the table it stands for.
class TableEmbedBuilder extends EmbedBuilder {
  const new({
    required this.lineHeight,
    required this.gridOffset,
    required this.lineThickness,
    required this.focusParent,
    required this.onChanged,
  });

  /// One cell of the page's grid.
  final int lineHeight;

  /// How far below the top of a line the grid's line falls. See
  /// [gridOffsetInLine].
  final double gridOffset;

  /// How thickly the page's own pattern is ruled.
  final int lineThickness;

  /// Where the cells' focus hangs. See [TableBlock.focusParent].
  final FocusNode? focusParent;

  /// Called when a cell is typed in, so that the note gets saved.
  final VoidCallback onChanged;

  @override
  String get key => TableEmbed.kType;

  /// A table takes a whole line, so it replaces that line's text
  /// rather than sitting in it.
  @override
  bool get expanded => true;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final data = embedContext.node.value.data;
    return TableBlock(
      data: TableData(
        // A table that came out of a file has been through
        // [quillReadable] and is typed; the copy is a last resort for
        // one that somehow wasn't, which shows its contents even
        // though typing in it would no longer reach the document.
        data is Map<String, dynamic>
            ? data
            : Map<String, dynamic>.from(data as Map? ?? const {}),
      ),
      cell: lineHeight.toDouble(),
      gridOffset: gridOffset,
      lineThickness: lineThickness,
      focusParent: focusParent,
      textStyle: embedContext.textStyle,
      readOnly: embedContext.readOnly,
      onChanged: onChanged,
    );
  }
}
