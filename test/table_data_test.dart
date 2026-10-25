import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/table_data.dart';

void main() {
  group('A table:', () {
    test('starts out empty, with the columns it was asked for', () {
      final table = TableData.sized(columns: 3, rows: 2, columnWidth: 5);

      expect(table.columns, 3);
      expect(table.rowCount, 2);
      expect(table.columnWidths, [5, 5, 5]);
      expect(table.rows, [
        ['', '', ''],
        ['', '', ''],
      ]);
    });

    test('is as wide as its columns add up to', () {
      final table = TableData.sized(columns: 2, rows: 1, columnWidth: 4);
      expect(table.widthAt(40), 8 * 40);
    });

    test('keeps what is typed into a cell', () {
      final table = TableData.sized(columns: 2, rows: 2, columnWidth: 4)
        ..setCell(1, 0, 'Montag');

      expect(table.cellAt(1, 0), 'Montag');
      expect(table.cellAt(0, 0), '', reason: 'only that one cell');
    });

    test('ignores a cell that is not there', () {
      final table = TableData.sized(columns: 1, rows: 1, columnWidth: 4)
        ..setCell(5, 5, 'nowhere');

      expect(table.rowCount, 1);
      expect(table.cellAt(5, 5), '');
    });

    test('adds a row below the one being written in', () {
      final table = TableData.sized(columns: 2, rows: 2, columnWidth: 4)
        ..setCell(0, 0, 'erste')
        ..setCell(1, 0, 'zweite')
        ..addRow(after: 0);

      expect(table.rowCount, 3);
      expect(
        [for (var row = 0; row < 3; row++) table.cellAt(row, 0)],
        ['erste', '', 'zweite'],
      );
    });

    test('adds a column beside the one being written in', () {
      final table = TableData.sized(columns: 2, rows: 1, columnWidth: 4)
        ..setCell(0, 0, 'links')
        ..setCell(0, 1, 'rechts')
        ..addColumn(after: 0);

      expect(table.columns, 3);
      expect(table.columnWidths.length, 3);
      expect(
        [for (var column = 0; column < 3; column++) table.cellAt(0, column)],
        ['links', '', 'rechts'],
      );
    });

    test('takes out a row or a column, with what was in it', () {
      final table = TableData.sized(columns: 2, rows: 2, columnWidth: 4)
        ..setCell(0, 0, 'a')
        ..setCell(0, 1, 'b')
        ..setCell(1, 0, 'c')
        ..removeRow(1);
      expect(table.rows, [
        ['a', 'b'],
      ]);

      table.removeColumn(0);
      expect(table.rows, [
        ['b'],
      ]);
    });

    test('never gives up its last row or column', () {
      final table = TableData.sized(columns: 1, rows: 1, columnWidth: 4)
        ..removeRow(0)
        ..removeColumn(0);

      expect(table.rowCount, 1, reason: 'a table of nothing is not a table');
      expect(table.columns, 1);
    });

    test('keeps columns wide enough to write in', () {
      final table = TableData.sized(columns: 1, rows: 1, columnWidth: 4)
        ..setColumnWidth(0, 0);
      expect(table.columnWidths.single, TableData.minColumnWidth);
    });

    test('fits a new table into the room on the page', () {
      expect(TableData.columnWidthsWithin(100, columns: 2), [
        TableData.defaultColumnWidth,
        TableData.defaultColumnWidth,
      ], reason: 'a wide page gets the usual columns');
      expect(TableData.columnWidthsWithin(9, columns: 2), [
        4,
        4,
      ], reason: 'a narrow page gets narrower columns instead of hanging off');
      expect(TableData.columnWidthsWithin(1, columns: 2), [
        TableData.minColumnWidth,
        TableData.minColumnWidth,
      ], reason: 'but never narrower than something can be written in');
    });
  });

  group('Dragging a column edge:', () {
    final table = TableData.sized(columns: 3, rows: 1, columnWidth: 4);

    test('snaps the column to whole cells of the grid', () {
      expect(
        table.widthFromDrag(column: 0, x: 249, cell: 40, roomInCells: 20),
        6,
        reason: '249 is a touch over six cells, so six',
      );
      expect(
        table.widthFromDrag(column: 0, x: 231, cell: 40, roomInCells: 20),
        6,
        reason: 'and a touch under six is six as well',
      );
    });

    test('is measured from the left of the column, not of the table', () {
      expect(
        table.widthFromDrag(column: 1, x: 400, cell: 40, roomInCells: 30),
        6,
        reason: 'the second column starts four cells in',
      );
    });

    test('keeps enough room to write in', () {
      expect(
        table.widthFromDrag(column: 0, x: 0, cell: 40, roomInCells: 20),
        TableData.minColumnWidth,
      );
      expect(
        table.widthFromDrag(column: 0, x: -500, cell: 40, roomInCells: 20),
        TableData.minColumnWidth,
      );
    });

    test('stops at the edge of the page', () {
      expect(
        table.widthFromDrag(column: 0, x: 4000, cell: 40, roomInCells: 20),
        12,
        reason: 'twenty cells across, less the eight the others take',
      );
    });

    test('knows where each edge falls', () {
      expect([for (var i = 0; i < 3; i++) table.edgeAfter(i)], [4, 8, 12]);
    });
  });

  group('A table out of a file:', () {
    test('reads rows and widths that are keyed by dynamic', () {
      // This is the shape a .sbn2 file hands back.
      final fromAFile = <String, dynamic>{
        'w': <dynamic>[3, 7],
        'r': <dynamic>[
          <dynamic>['Begriff', 'Bedeutung'],
        ],
      };
      final table = TableData(fromAFile);

      expect(table.columnWidths, [3, 7]);
      expect(table.cellAt(0, 1), 'Bedeutung');
    });

    test('writes what is typed back into the same map', () {
      // The map is the document's own: a table is edited in place, so
      // that typing in a cell isn't a change to the whole line.
      final held = <String, dynamic>{
        'w': <dynamic>[4],
        'r': <dynamic>[
          <dynamic>['alt'],
        ],
      };
      TableData(held).setCell(0, 0, 'neu');

      expect((held['r'] as List).first, ['neu']);
    });

    test('copes with a row that is short of cells', () {
      const table = TableData(<String, dynamic>{
        'w': <dynamic>[4, 4, 4],
        'r': <dynamic>[
          <dynamic>['nur eine'],
        ],
      });

      expect(table.rows, [
        ['nur eine', '', ''],
      ]);
    });

    test('copes with a table that says nothing at all', () {
      const table = TableData(<String, dynamic>{});

      expect(table.columns, 1);
      expect(table.rowCount, 1);
      expect(table.cellAt(0, 0), '');
    });
  });
}
