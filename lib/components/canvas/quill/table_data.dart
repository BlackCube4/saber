import 'dart:math';

/// A table in a page's text: cells kept to the page's grid.
///
/// This is a view onto the map the document holds, not a copy of it.
/// Typing in a cell changes that map in place, which is what keeps the
/// text out of the document's own undo history: a table is edited with
/// its own text fields, so every keystroke would otherwise be a change
/// to the line the table sits on, and the fields would be rebuilt from
/// under the caret.
class TableData {
  const new(this.json);

  /// A table of empty cells.
  factory sized({
    required int columns,
    required int rows,
    required int columnWidth,
  }) => TableData(<String, dynamic>{
    'w': <dynamic>[for (var i = 0; i < max(columns, 1); i++) columnWidth],
    'r': <dynamic>[
      for (var row = 0; row < max(rows, 1); row++)
        <dynamic>[for (var i = 0; i < max(columns, 1); i++) ''],
    ],
  });

  /// The map the document holds, which is also what is written to the
  /// file.
  ///
  /// Kept deliberately short, like the rest of the format: `w` is the
  /// width of each column in cells of the grid, `r` the rows of text.
  final Map<String, dynamic> json;

  /// How wide each column is, in cells of the grid.
  ///
  /// Never empty and never narrower than [minColumnWidth], whatever
  /// the file said.
  List<int> get columnWidths {
    final widths = [
      for (final width in json['w'] as List? ?? const [])
        max(minColumnWidth, (width as num?)?.toInt() ?? defaultColumnWidth),
    ];
    return widths.isEmpty ? [defaultColumnWidth] : widths;
  }

  int get columns => columnWidths.length;

  /// The rows of text, each padded out to [columns] cells.
  List<List<String>> get rows {
    final width = columns;
    final rows = [
      for (final row in json['r'] as List? ?? const [])
        <String>[for (final cell in row as List? ?? const []) '${cell ?? ''}'],
    ];
    if (rows.isEmpty) rows.add(<String>[]);
    for (final row in rows) {
      while (row.length < width) {
        row.add('');
      }
      if (row.length > width) row.removeRange(width, row.length);
    }
    return rows;
  }

  int get rowCount => rows.length;

  String cellAt(int row, int column) {
    final rows = this.rows;
    if (row < 0 || row >= rows.length) return '';
    final cells = rows[row];
    return column < 0 || column >= cells.length ? '' : cells[column];
  }

  /// How wide this table is, on a page whose grid is [cell] across.
  double widthAt(double cell) =>
      columnWidths.fold(0, (sum, width) => sum + width) * cell;

  /// How many cells of the grid this table covers.
  ///
  /// [linesIn] says how many lines a cell's text wraps into in a
  /// column that many cells wide; a row is as tall as its fullest
  /// cell, in whole cells. This is what tells the editor how far down
  /// the page the text after a table starts, so it has to come out as
  /// the laid-out table's own height.
  int heightInCells(int Function(String text, int columnWidthInCells) linesIn) {
    final widths = columnWidths;
    var cells = 0;
    for (final row in rows) {
      var tallest = 1;
      for (var column = 0; column < row.length; column++) {
        tallest = max(tallest, linesIn(row[column], widths[column]));
      }
      cells += tallest;
    }
    return cells;
  }

  /// Where the edge after [column] falls, in cells of the grid.
  int edgeAfter(int column) {
    final widths = columnWidths;
    var cells = 0;
    for (var i = 0; i <= column && i < widths.length; i++) {
      cells += widths[i];
    }
    return cells;
  }

  /// The width, in whole cells, that dragging the edge after [column]
  /// to [x] gives that column.
  ///
  /// [x] is in pixels from the left of the table. The width snaps to
  /// the grid, keeps enough room to write in, and stops at the edge
  /// of the page rather than taking the table off it.
  int widthFromDrag({
    required int column,
    required double x,
    required double cell,
    required int roomInCells,
  }) {
    final widths = columnWidths;
    if (column < 0 || column >= widths.length) return minColumnWidth;

    final before = edgeAfter(column) - widths[column];
    var after = 0;
    for (var i = column + 1; i < widths.length; i++) {
      after += widths[i];
    }

    final wanted = (x / cell - before).round();
    final room = roomInCells - before - after;
    return wanted.clamp(minColumnWidth, max(minColumnWidth, room));
  }

  void setCell(int row, int column, String text) {
    final rows = this.rows;
    if (row < 0 || row >= rows.length) return;
    if (column < 0 || column >= rows[row].length) return;
    _writeRows(rows..[row][column] = text);
  }

  void addRow({int? after}) {
    final rows = this.rows;
    rows.insert(after == null ? rows.length : after + 1, <String>[
      for (var i = 0; i < columns; i++) '',
    ]);
    _writeRows(rows);
  }

  /// Takes out a row, unless it is the only one left.
  void removeRow(int row) {
    final rows = this.rows;
    if (rows.length <= 1 || row < 0 || row >= rows.length) return;
    _writeRows(rows..removeAt(row));
  }

  void addColumn({int? after}) {
    final widths = columnWidths;
    final at = after == null ? widths.length : after + 1;
    // Read before either is written: the rows are read against the
    // columns, so changing the widths first would cut them short.
    final rows = this.rows;
    _writeWidths(widths..insert(at, defaultColumnWidth));
    _writeRows([for (final row in rows) row..insert(at, '')]);
  }

  /// Takes out a column, unless it is the only one left.
  void removeColumn(int column) {
    final widths = columnWidths;
    if (widths.length <= 1 || column < 0 || column >= widths.length) return;
    final rows = this.rows;
    _writeWidths(widths..removeAt(column));
    _writeRows([for (final row in rows) row..removeAt(column)]);
  }

  /// Sets how many cells of the grid a column spans.
  void setColumnWidth(int column, int cells) {
    final widths = columnWidths;
    if (column < 0 || column >= widths.length) return;
    _writeWidths(widths..[column] = max(minColumnWidth, cells));
  }

  /// Rebuilds the lists rather than changing them where they lie: what
  /// comes back out of a file may be a list that can't be grown, and
  /// a table is small enough that it doesn't matter.
  void _writeRows(List<List<String>> rows) => json['r'] = <dynamic>[
    for (final row in rows) <dynamic>[...row],
  ];
  void _writeWidths(List<int> widths) => json['w'] = <dynamic>[...widths];

  /// A column narrower than this has no room for anything.
  static const minColumnWidth = 2;
  static const defaultColumnWidth = 6;

  /// What a table looks like when it is first put in: wide enough to
  /// be worth having, small enough to grow by hand.
  static const defaultColumns = 2;
  static const defaultRows = 3;

  /// The widths a new table gets so that it fits in [cells] cells of
  /// the grid across the page.
  ///
  /// A table is never put in wider than the page it sits on, however
  /// narrow that leaves the columns.
  static List<int> columnWidthsWithin(int cells, {int columns = 2}) {
    final room = max(cells, minColumnWidth * columns);
    final width = min(defaultColumnWidth, room ~/ columns);
    return [for (var i = 0; i < columns; i++) max(minColumnWidth, width)];
  }
}
