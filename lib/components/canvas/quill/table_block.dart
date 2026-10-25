import 'dart:math';

import 'package:defer_pointer/defer_pointer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:saber/components/canvas/quill/table_data.dart';
import 'package:saber/i18n/strings.g.dart';

/// A table drawn into a page's grid.
///
/// Every column is a whole number of cells wide and every row a whole
/// number of cells tall, so that the lines of the table fall on the
/// lines of the paper. A cell whose text wraps makes its row taller by
/// another cell rather than by however much the text needed.
class TableBlock extends StatefulWidget {
  const new({
    super.key,
    required this.data,
    required this.cell,
    required this.gridOffset,
    required this.lineThickness,
    required this.textStyle,
    required this.readOnly,
    required this.focusParent,
    required this.onChanged,
  });

  final TableData data;

  /// One cell of the page's grid.
  final double cell;

  /// How far below the top of this line the grid's line falls. The
  /// table is lifted onto the grid by it.
  final double gridOffset;

  /// How thickly the page's own pattern is ruled.
  ///
  /// The table draws itself a little heavier, so that it still reads
  /// as a table on paper with a heavy grid.
  final int lineThickness;

  /// The style the rest of the page is written in.
  final TextStyle textStyle;

  final bool readOnly;

  /// Where the cells' focus hangs in the focus tree.
  ///
  /// Outside the editor, deliberately. A table's cells sit inside the
  /// editor's widgets, so their focus would hang under the editor's
  /// too — and the editor counts itself focused while anything under
  /// it is. It would then go on drawing a caret of its own, holding
  /// the keyboard open, and pushing its own text into whatever has
  /// the keyboard: the cell being written in, which ends up holding
  /// the editor's text instead of its own.
  final FocusNode? focusParent;

  /// Called after anything is typed or a row or column is added, so
  /// that the note is saved: the text of a table lives in the
  /// document's map, which is changed in place. See [TableData].
  final VoidCallback onChanged;

  /// How thick a table's lines are drawn on paper ruled [lineThickness]
  /// thick.
  ///
  /// Always heavier than the pattern underneath: the pattern is drawn
  /// faintly in blue, a table in the colour of the writing, and on a
  /// heavily ruled page a table drawn as thin as the ruling is lost
  /// among it.
  static double lineThicknessFor(int lineThickness) => lineThickness + 1.0;

  /// Names the cell at [row] and [column], so that a tap can find
  /// one.
  static Key cellKey(int row, int column) =>
      ValueKey('table cell $row:$column');

  /// The room a cell leaves around its text, so that the writing
  /// doesn't touch the table's lines.
  static EdgeInsets cellPadding(double cell) =>
      EdgeInsets.symmetric(horizontal: cell * 0.15);

  /// How much room a cell's text has in a column that is
  /// [columnWidthInCells] cells wide.
  ///
  /// What measures a table without laying it out — to tell how many
  /// rows of the grid it covers — has to measure against this.
  static double textWidthIn(double cell, int columnWidthInCells) =>
      columnWidthInCells * cell - cellPadding(cell).horizontal;

  @override
  State<TableBlock> createState() => _TableBlockState();
}

class _TableBlockState extends State<TableBlock> {
  /// The one text field a table has, lent to the cell being written
  /// in.
  ///
  /// A cell that is not being written in is drawn as text, which is
  /// all it has to be. A text field is an expensive thing to leave
  /// lying about — it carries a focus node, gesture recognisers, a
  /// connection to the keyboard and a blinking caret — and a page
  /// full of tables would otherwise carry dozens of them through
  /// every frame it is scrolled past.
  final _field = TextEditingController();

  /// The focus of the cell being written in.
  ///
  /// A fresh one every time the field is handed to another cell. It
  /// is the same field in a different place, so the focus would not
  /// change hands — and a text field that is built already focused
  /// never attaches itself to the keyboard. What was typed into the
  /// second cell then went nowhere at all.
  late var _fieldFocus = _aFocusNode();

  FocusNode _aFocusNode() =>
      FocusNode(debugLabel: 'Table cell')..addListener(_focusChanged);

  /// Which cell is being written in, if any.
  _CellId? _editing;

  void _focusChanged() {
    if (_fieldFocus.hasFocus || _editing == null) return;
    setState(() => _editing = null);
  }

  /// Hands the field to [cell] and puts the caret in it.
  void _write(_CellId cell, {bool atTheEnd = true}) {
    if (_editing == cell) return;
    final text = widget.data.cellAt(cell.row, cell.column);
    final letGo = _fieldFocus;
    setState(() {
      _editing = cell;
      _fieldFocus = _aFocusNode();
      _field.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: atTheEnd ? text.length : 0),
      );
    });
    _fieldFocus.requestFocus();

    // Once the cell it belonged to is plain text again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      letGo
        ..removeListener(_focusChanged)
        ..dispose();
    });
  }

  @override
  void dispose() {
    _field.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  /// Puts the caret in the cell [columns] to the right and [rows]
  /// down, if there is one.
  ///
  /// Past the last cell of the last row a new row is added, the way a
  /// table behaves everywhere else.
  void _move({int columns = 0, int rows = 0, bool growing = false}) {
    final from = _editing;
    if (from == null) return;
    final data = widget.data;

    var column = from.column + columns;
    var row = from.row + rows;
    if (column >= data.columns) {
      column = 0;
      row += 1;
    } else if (column < 0) {
      column = data.columns - 1;
      row -= 1;
    }
    if (row < 0) return;
    if (row >= data.rowCount) {
      // Only tab carries on past the last cell. An arrow key at the
      // bottom of the table has nowhere to go, and adding a row for
      // it would add one every time the key is held down.
      if (!growing) return;
      setState(() {
        data.addRow();
        widget.onChanged();
      });
    }
    _write(_CellId(row, column));
  }

  /// Moves the caret a line up or down inside [cell], and says
  /// whether there was a line to move to.
  ///
  /// The cell's own text is walked first, so that an arrow key in a
  /// cell whose text wraps does what it does anywhere else. Only from
  /// the first or last line does the caret leave for another cell.
  ///
  /// Done here rather than left to the text field: the editor around
  /// the table answers the field's keys for it, and this is the one
  /// pair of keys that cannot be handed back. See [_TheFieldsOwn].
  bool _moveInsideCell(_CellId cell, {required bool down}) {
    final field = _field;
    final selection = field.selection;
    if (!selection.isValid || !selection.isCollapsed) return false;

    final widths = widget.data.columnWidths;
    if (cell.column < 0 || cell.column >= widths.length) return false;
    final painter =
        TextPainter(
          text: TextSpan(text: field.text, style: widget.textStyle),
          textDirection: TextDirection.ltr,
        )..layout(
          maxWidth: TableBlock.textWidthIn(widget.cell, widths[cell.column]),
        );

    // A line of a cell is one cell of the grid tall, like every other
    // line on the page.
    final at = painter.getOffsetForCaret(
      TextPosition(offset: selection.baseOffset),
      Rect.zero,
    );
    final target = Offset(at.dx, at.dy + (down ? widget.cell : -widget.cell));
    if (target.dy < 0 || target.dy >= painter.height) return false;

    final moved = painter.getPositionForOffset(target);
    field.selection = TextSelection.collapsed(
      offset: moved.offset,
      affinity: moved.affinity,
    );
    return true;
  }

  /// How wide a column's edge is to take hold of.
  static double _grip(double cell) => cell * 0.4;

  /// How many cells of the grid the table has across the page.
  static int _roomInCells(
    BoxConstraints constraints,
    double cell,
    TableData data,
  ) => constraints.maxWidth.isFinite
      ? (constraints.maxWidth / cell).floor()
      : data.columns * TableData.defaultColumnWidth;

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }

    final editing = _editing;
    if (editing == null) return KeyEventResult.ignored;

    switch (event.logicalKey) {
      case LogicalKeyboardKey.tab:
        _move(columns: keyboard.isShiftPressed ? -1 : 1, growing: true);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        if (!_moveInsideCell(editing, down: true)) _move(rows: 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        if (!_moveInsideCell(editing, down: false)) _move(rows: -1);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell;
    final data = widget.data;
    final widths = data.columnWidths;
    final lines = (widget.textStyle.color ?? Colors.black).withValues(
      alpha: 0.8,
    );
    final thickness = TableBlock.lineThicknessFor(widget.lineThickness);

    // Its own sheet of material: a text field needs one above it, and
    // a page's canvas is no more a sheet of material than paper is.
    final table = Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var row = 0; row < data.rowCount; row++)
            _RowOnTheGrid(
              cell: cell,
              columnWidths: [for (final width in widths) width * cell],
              lines: lines,
              thickness: thickness,
              firstRow: row == 0,
              children: [
                for (var column = 0; column < widths.length; column++)
                  _Cell(
                    key: TableBlock.cellKey(row, column),
                    text: data.cellAt(row, column),
                    // Only the cell being written in is a text field.
                    // See [_field].
                    field: _editing == _CellId(row, column) && !widget.readOnly
                        ? _field
                        : null,
                    focusNode: _fieldFocus,
                    focusParent: widget.focusParent,
                    actions: _asTheFieldWould,
                    style: widget.textStyle,
                    cell: cell,
                    onTap: widget.readOnly
                        ? null
                        : () => _write(_CellId(row, column)),
                    onChanged: (text) {
                      data.setCell(row, column, text);
                      widget.onChanged();
                    },
                  ),
              ],
            ),
        ],
      ),
    );

    final editing = _editing;
    return Transform.translate(
      // Onto the grid: the line this table sits on starts between two
      // of the grid's lines, and the table belongs on them.
      offset: Offset(0, widget.gridOffset - cell),
      child: Focus(
        onKeyEvent: (_, event) => _onKey(event),
        skipTraversal: true,
        canRequestFocus: false,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            clipBehavior: Clip.none,
            children: [
              table,
              if (!widget.readOnly)
                for (var column = 0; column < widths.length; column++)
                  Positioned(
                    left: data.edgeAfter(column) * cell - _grip(cell) / 2,
                    top: 0,
                    bottom: 0,
                    width: _grip(cell),
                    child: _ColumnEdge(
                      cell: cell,
                      showing: editing != null,
                      onDragged: (x) => setState(() {
                        data.setColumnWidth(
                          column,
                          data.widthFromDrag(
                            column: column,
                            x: x,
                            cell: cell,
                            roomInCells: _roomInCells(constraints, cell, data),
                          ),
                        );
                        widget.onChanged();
                      }),
                    ),
                  ),
              if (editing != null && !widget.readOnly)
                Positioned(
                  left: 0,
                  // Hanging into the line below, so that it covers no
                  // part of the table itself. A child drawn outside
                  // its parent is not offered pointers in the normal
                  // way, so it asks the canvas for them.
                  bottom: -cell * 0.95,
                  child: DeferPointer(
                    paintOnTop: true,
                    child: _TableControls(
                      cell: cell,
                      at: editing,
                      data: data,
                      roomInCells: _roomInCells(constraints, cell, data),
                      onChanged: () => setState(widget.onChanged),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where a cell is, to tell its text field and caret from the others'.
@immutable
class _CellId {
  const new(this.row, this.column);
  final int row, column;

  @override
  bool operator ==(Object other) =>
      other is _CellId && other.row == row && other.column == column;
  @override
  int get hashCode => Object.hash(row, column);
  @override
  String toString() => '$row:$column';
}

/// The text in one cell.
///
/// Plain text until it is written in, when it is handed the table's
/// one text field. See [_TableBlockState._field].
class _Cell extends StatelessWidget {
  const new({
    super.key,
    required this.text,
    required this.field,
    required this.focusNode,
    required this.focusParent,
    required this.actions,
    required this.style,
    required this.cell,
    required this.onTap,
    required this.onChanged,
  });

  /// What is written in this cell.
  final String text;

  /// The table's text field, when this is the cell it has been lent
  /// to, and null for every other cell.
  final TextEditingController? field;

  final FocusNode focusNode;

  /// See [TableBlock.focusParent].
  final FocusNode? focusParent;

  /// See [_TheFieldsOwn].
  final Map<Type, Action<Intent>> actions;

  final TextStyle style;
  final double cell;

  /// Called when this cell is tapped, to be written in. Null in a
  /// note that is only being read.
  final VoidCallback? onTap;

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final padding = TableBlock.cellPadding(cell);
    // A style that inherits nothing has to name its baseline, which
    // the page's paragraph style has no need of and doesn't.
    final style = this.style.textBaseline == null
        ? this.style.copyWith(textBaseline: TextBaseline.alphabetic)
        : this.style;

    final field = this.field;
    if (field == null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: padding,
          child: Text(text, style: style),
        ),
      );
    }

    return Padding(
      padding: padding,
      child: Actions(
        // The editor claims the keys of every text field inside it,
        // down to backspace, and answers them by replacing the
        // field's text with the document's own. These hand each one
        // back to the field it was meant for. See [_TheFieldsOwn].
        actions: actions,
        child: Focus(
          parentNode: focusParent,
          skipTraversal: true,
          canRequestFocus: false,
          child: TextField(
            controller: field,
            focusNode: focusNode,
            style: style,
            strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
            cursorColor: style.color,
            cursorWidth: 1,
            maxLines: null,
            autofocus: true,
            decoration: _nothingAroundTheText,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}

/// The edge between two columns, to take hold of and drag.
///
/// It is drawn only while the table is being written in, so that a
/// table that is just being read has nothing on it that isn't part of
/// the table.
class _ColumnEdge extends StatelessWidget {
  const new({
    required this.cell,
    required this.showing,
    required this.onDragged,
  });

  final double cell;
  final bool showing;

  /// Called with how far from the left of the table the edge was
  /// dragged to.
  final ValueChanged<double> onDragged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: TextFieldTapRegion(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) {
            final box = context.findRenderObject() as RenderBox?;
            final table = box?.parent;
            if (box == null || table is! RenderBox) return;
            onDragged(table.globalToLocal(details.globalPosition).dx);
          },
          child: Center(
            child: AnimatedOpacity(
              opacity: showing ? 1 : 0,
              duration: const Duration(milliseconds: 120),
              child: SizedBox(
                width: cell * 0.1,
                height: cell * 0.5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.all(Radius.circular(cell)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nothing of the field itself: the table draws its own lines, and
/// any padding would put the writing off the grid.
///
/// Every border is named, not just [InputDecoration.border]: a theme
/// that sets `enabledBorder` and `focusedBorder` — Yaru does, with
/// rounded corners — would otherwise draw a rounded box inside every
/// square cell. The constraints are cleared for the same reason, so
/// that a cell is as tall as its text and not as tall as a button.
const _nothingAroundTheText = InputDecoration(
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  disabledBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  focusedErrorBorder: InputBorder.none,
  filled: false,
  isCollapsed: true,
  isDense: true,
  contentPadding: EdgeInsets.zero,
  constraints: BoxConstraints(),
);

/// Hands an intent back to the text field it was meant for.
///
/// A text field's own actions are overridable on purpose, so that
/// something around it can answer them instead — which is what the
/// editor does for its own sake, since it is a text field of a kind
/// too. A table's cells sit inside it and would be answered along
/// with it: pressing backspace in a cell left the cell holding the
/// whole document's text. An action of this kind is found first,
/// being nearer, and passes the intent on to the field's own.
class _TheFieldsOwn<T extends Intent> extends Action<T> {
  @override
  Object? invoke(T intent) => callingAction?.invoke(intent);

  @override
  bool get isActionEnabled => callingAction?.isActionEnabled ?? false;

  @override
  bool isEnabled(T intent) => callingAction?.isEnabled(intent) ?? false;

  @override
  bool consumesKey(T intent) => callingAction?.consumesKey(intent) ?? false;
}

/// The intents the editor answers for the whole of itself, which in a
/// cell belong to the cell.
///
/// The two that move the caret a line up or down are missing on
/// purpose: the field's own action for them is declared with a wider
/// intent than the key it is registered under, so it cannot be handed
/// back. The table answers those itself, in
/// [_TableBlockState._moveInsideCell].
final _asTheFieldWould = <Type, Action<Intent>>{
  DeleteCharacterIntent: _TheFieldsOwn<DeleteCharacterIntent>(),
  DeleteToNextWordBoundaryIntent:
      _TheFieldsOwn<DeleteToNextWordBoundaryIntent>(),
  DeleteToLineBreakIntent: _TheFieldsOwn<DeleteToLineBreakIntent>(),
  ExtendSelectionByCharacterIntent:
      _TheFieldsOwn<ExtendSelectionByCharacterIntent>(),
  ExtendSelectionToNextWordBoundaryIntent:
      _TheFieldsOwn<ExtendSelectionToNextWordBoundaryIntent>(),
  ExtendSelectionToNextWordBoundaryOrCaretLocationIntent:
      _TheFieldsOwn<ExtendSelectionToNextWordBoundaryOrCaretLocationIntent>(),
  ExtendSelectionToLineBreakIntent:
      _TheFieldsOwn<ExtendSelectionToLineBreakIntent>(),
  ExtendSelectionToDocumentBoundaryIntent:
      _TheFieldsOwn<ExtendSelectionToDocumentBoundaryIntent>(),
  ExpandSelectionToLineBreakIntent:
      _TheFieldsOwn<ExpandSelectionToLineBreakIntent>(),
  ExpandSelectionToDocumentBoundaryIntent:
      _TheFieldsOwn<ExpandSelectionToDocumentBoundaryIntent>(),
  SelectAllTextIntent: _TheFieldsOwn<SelectAllTextIntent>(),
  CopySelectionTextIntent: _TheFieldsOwn<CopySelectionTextIntent>(),
  PasteTextIntent: _TheFieldsOwn<PasteTextIntent>(),
  ReplaceTextIntent: _TheFieldsOwn<ReplaceTextIntent>(),
  UpdateSelectionIntent: _TheFieldsOwn<UpdateSelectionIntent>(),
  UndoTextIntent: _TheFieldsOwn<UndoTextIntent>(),
  RedoTextIntent: _TheFieldsOwn<RedoTextIntent>(),
  ScrollToDocumentBoundaryIntent:
      _TheFieldsOwn<ScrollToDocumentBoundaryIntent>(),
};

/// Adds and removes rows and columns, shown while a cell is in use.
///
/// The plus and minus on their own would not say whether they mean a
/// row or a column, so each pair sits behind the shape it works on.
class _TableControls extends StatelessWidget {
  const new({
    required this.cell,
    required this.at,
    required this.data,
    required this.roomInCells,
    required this.onChanged,
  });

  final double cell;
  final _CellId at;
  final TableData data;

  /// How many cells of the grid the table has to grow into before it
  /// would reach past the edge of the page.
  final int roomInCells;

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final used = data.columnWidths.fold(0, (sum, width) => sum + width);
    final roomForAnother = used + TableData.minColumnWidth <= roomInCells;

    // Without this, tapping a button counts as a tap outside the cell
    // being written in: the cell loses the focus, the controls go
    // away with it, and the tap lands on nothing at all.
    return TextFieldTapRegion(
      child: Material(
        color: Color.alphaBlend(
          colorScheme.primary.withValues(alpha: 0.18),
          colorScheme.surface,
        ),
        borderRadius: BorderRadius.all(Radius.circular(cell * 0.35)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: cell * 0.15),
          child: Row(
            children: [
              Icon(
                Icons.table_rows_outlined,
                size: cell * 0.45,
                color: colorScheme.primary,
              ),
              _ControlButton(
                cell: cell,
                icon: Icons.add,
                tooltip: t.editor.table.addRow,
                onPressed: () {
                  data.addRow(after: at.row);
                  onChanged();
                },
              ),
              _ControlButton(
                cell: cell,
                icon: Icons.remove,
                tooltip: t.editor.table.removeRow,
                onPressed: data.rowCount <= 1
                    ? null
                    : () {
                        data.removeRow(at.row);
                        onChanged();
                      },
              ),
              SizedBox(width: cell * 0.2),
              Icon(
                Icons.view_week_outlined,
                size: cell * 0.45,
                color: colorScheme.primary,
              ),
              _ControlButton(
                cell: cell,
                icon: Icons.add,
                tooltip: t.editor.table.addColumn,
                onPressed: !roomForAnother
                    ? null
                    : () {
                        data.addColumn(after: at.column);
                        onChanged();
                      },
              ),
              _ControlButton(
                cell: cell,
                icon: Icons.remove,
                tooltip: t.editor.table.removeColumn,
                onPressed: data.columns <= 1
                    ? null
                    : () {
                        data.removeColumn(at.column);
                        onChanged();
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the pill's buttons. Not a material button: a table is drawn
/// in page previews too, where there is no [Overlay] to put the ink
/// and the tooltip in.
class _ControlButton extends StatelessWidget {
  const new({
    required this.cell,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final double cell;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return GestureDetector(
      onTap: onPressed,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: cell * 0.7,
        height: cell * 0.8,
        child: Center(
          child: Icon(
            icon,
            size: cell * 0.5,
            color: onPressed == null
                ? colorScheme.onSurface.withValues(alpha: 0.3)
                : colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

/// One row of a table: as tall as its text needs, rounded up to whole
/// cells of the grid, with the table's lines drawn around it.
class _RowOnTheGrid extends MultiChildRenderObjectWidget {
  const new({
    required this.cell,
    required this.columnWidths,
    required this.lines,
    required this.thickness,
    required this.firstRow,
    required super.children,
  });

  final double cell;
  final List<double> columnWidths;
  final Color lines;
  final double thickness;

  /// Whether to draw the line along the top as well, which only the
  /// first row needs: every other row's top is the row above's bottom.
  final bool firstRow;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRowOnTheGrid(cell, columnWidths, lines, thickness, firstRow);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRowOnTheGrid renderObject,
  ) {
    renderObject
      ..cell = cell
      ..columnWidths = columnWidths
      ..lines = lines
      ..thickness = thickness
      ..firstRow = firstRow;
  }
}

class _RowData extends ContainerBoxParentData<RenderBox>;

class _RenderRowOnTheGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowData> {
  // Positional, because a named parameter can't be given straight to
  // a private field.
  new(
    this._cell,
    this._columnWidths,
    this._lines,
    this._thickness,
    this._firstRow,
  );

  double _cell;
  double get cell => _cell;
  set cell(double value) {
    if (value == _cell) return;
    _cell = value;
    markNeedsLayout();
  }

  List<double> _columnWidths;
  List<double> get columnWidths => _columnWidths;
  set columnWidths(List<double> value) {
    if (listEquals(value, _columnWidths)) return;
    _columnWidths = value;
    markNeedsLayout();
  }

  Color _lines;
  Color get lines => _lines;
  set lines(Color value) {
    if (value == _lines) return;
    _lines = value;
    markNeedsPaint();
  }

  double _thickness;
  double get thickness => _thickness;
  set thickness(double value) {
    if (value == _thickness) return;
    _thickness = value;
    markNeedsPaint();
  }

  bool _firstRow;
  bool get firstRow => _firstRow;
  set firstRow(bool value) {
    if (value == _firstRow) return;
    _firstRow = value;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowData) child.parentData = _RowData();
  }

  /// How tall this row is: enough for the fullest cell, rounded up to
  /// whole cells of the grid.
  double _heightFor(double tallestCell) {
    if (cell <= 0) return tallestCell;
    final cells = max(1, (tallestCell / cell - 0.01).ceil());
    return cells * cell;
  }

  @override
  void performLayout() {
    var tallest = 0.0;
    var child = firstChild;
    var column = 0;
    while (child != null) {
      final width = column < columnWidths.length ? columnWidths[column] : cell;
      child.layout(
        BoxConstraints(minWidth: width, maxWidth: width),
        parentUsesSize: true,
      );
      tallest = max(tallest, child.size.height);
      child = (child.parentData! as _RowData).nextSibling;
      column++;
    }

    final height = _heightFor(tallest);
    size = constraints.constrain(
      Size(columnWidths.fold(0, (sum, width) => sum + width), height),
    );

    var x = 0.0;
    child = firstChild;
    column = 0;
    while (child != null) {
      (child.parentData! as _RowData).offset = Offset(x, 0);
      x += column < columnWidths.length ? columnWidths[column] : cell;
      child = (child.parentData! as _RowData).nextSibling;
      column++;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final paint = Paint()
      ..color = lines
      ..strokeWidth = thickness
      ..style = PaintingStyle.stroke;

    final rect = offset & size;
    canvas.drawLine(rect.bottomLeft, rect.bottomRight, paint);
    if (firstRow) canvas.drawLine(rect.topLeft, rect.topRight, paint);

    var x = rect.left;
    canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), paint);
    for (final width in columnWidths) {
      x += width;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), paint);
    }

    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
