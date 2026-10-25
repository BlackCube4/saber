import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/delta_json.dart';
import 'package:saber/components/canvas/quill/table_data.dart';
import 'package:saber/components/canvas/quill/table_embed.dart';
import 'package:saber/data/editor/text_padding.dart';

/// What a `.sbn2` file hands back: the same contents, but keyed by
/// dynamic rather than by String, since that is all BSON knows.
///
/// Reading a note with a table in it has to cope with this, the way
/// reading one with a voice note in it does.
Object? asAFileWouldGiveItBack(Object? value) => switch (value) {
  final Map<dynamic, dynamic> map => <dynamic, dynamic>{
    for (final entry in map.entries)
      entry.key as dynamic: asAFileWouldGiveItBack(entry.value),
  },
  final List<dynamic> list => <dynamic>[
    for (final item in list) asAFileWouldGiveItBack(item),
  ],
  _ => value,
};

/// The table in [document], as the editor gets at it.
TableData tableIn(Document document) {
  final op = document.toDelta().toList().firstWhere(
    (op) => TableEmbed.isOne(op.data),
  );
  return TableData((op.data as Map)[TableEmbed.kType] as Map<String, dynamic>);
}

void main() {
  /// A document with a filled-in table and a line of writing after it.
  Document aNoteWithATable() {
    final table = TableData.sized(columns: 2, rows: 2, columnWidth: 5)
      ..setCell(0, 0, 'Begriff')
      ..setCell(0, 1, 'Bedeutung')
      ..setCell(1, 0, 'Delta');

    final document = Document();
    document.insert(0, TableEmbed(table));
    document.insert(1, '\nund weiter im Text');
    return document;
  }

  group('A table written down and read back:', () {
    test('comes back with its cells and column widths', () {
      final written = aNoteWithATable().toDelta().toJson();

      final read = Document.fromJson(
        quillReadable(asAFileWouldGiveItBack(written)! as List),
      );
      final table = tableIn(read);

      expect(table.columnWidths, [5, 5]);
      expect(table.rowCount, 2);
      expect(table.cellAt(0, 0), 'Begriff');
      expect(table.cellAt(0, 1), 'Bedeutung');
      expect(table.cellAt(1, 0), 'Delta');
      expect(table.cellAt(1, 1), '');
    });

    test('leaves the writing around it where it was', () {
      final read = Document.fromJson(
        quillReadable(
          asAFileWouldGiveItBack(aNoteWithATable().toDelta().toJson())! as List,
        ),
      );
      expect(read.toPlainText(), contains('und weiter im Text'));
    });

    test('can be typed in again once it has been read back', () {
      // The whole point of typing the maps on the way in: a table
      // read from a file is edited in place, so anything that came
      // back as a map keyed by dynamic would throw on the first
      // keystroke instead of saving.
      final read = Document.fromJson(
        quillReadable(
          asAFileWouldGiveItBack(aNoteWithATable().toDelta().toJson())! as List,
        ),
      );

      tableIn(read).setCell(1, 1, 'ein Unterschied');

      final writtenAgain = Document.fromJson(
        quillReadable(read.toDelta().toJson()),
      );
      expect(tableIn(writtenAgain).cellAt(1, 1), 'ein Unterschied');
    });

    test('is refused by Quill without the typing', () {
      // Guards the reason quillReadable exists at all: this is the
      // failure it was written for.
      expect(
        () => Document.fromJson(
          asAFileWouldGiveItBack(aNoteWithATable().toDelta().toJson())! as List,
        ),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Finding the rows a table covers:', () {
    /// The document the editor would be looking at: a line of text, a
    /// table, and a line of text after it.
    Document aNoteAroundATable(TableData table) {
      final document = Document();
      document.insert(0, 'Vorlesung\n');
      document.insert(10, TableEmbed(table));
      document.insert(11, '\ndanach');
      return document;
    }

    test('knows which line a table sits on', () {
      final table = TableData.sized(columns: 2, rows: 3, columnWidth: 4);
      final document = aNoteAroundATable(table);

      expect(tableOnRow(document, 0), isNull, reason: 'that line is text');
      expect(tableOnRow(document, 1)?.rowCount, 3);
      expect(tableOnRow(document, 2), isNull);
      expect(tableOnRow(document, 99), isNull);
    });

    test('a table covers a row of the grid for each of its own', () {
      final table = TableData.sized(columns: 2, rows: 3, columnWidth: 4);
      expect(table.heightInCells((text, columnWidth) => 1), 3);
    });

    test('and more where a cell wraps', () {
      final table = TableData.sized(columns: 2, rows: 2, columnWidth: 4)
        ..setCell(0, 1, 'lang');
      expect(
        table.heightInCells((text, columnWidth) => text == 'lang' ? 3 : 1),
        4,
        reason: 'the wrapping row is three rows tall, the other one',
      );
    });

    test('so a tap on a table lands on the table, not past it', () {
      // This is what went wrong: a table counts as one line of the
      // document but covers three rows of the grid, so every tap on
      // it was reckoned to be on an empty row below — which put the
      // caret there and padded the document out to reach it.
      final table = TableData.sized(columns: 2, rows: 3, columnWidth: 4);
      final document = aNoteAroundATable(table);
      final text = document.toPlainText();

      int measure(int row, String paragraph) =>
          tableOnRow(document, row)?.heightInCells((_, _) => 1) ?? 1;

      expect(
        [
          for (var visual = 0; visual < 6; visual++)
            TextPadding.rowForVisualRow(text, visual, measure),
        ],
        [0, 1, 1, 1, 2, 3],
        reason: 'the three rows the table covers all belong to its line',
      );
    });
  });

  group('Putting a table in:', () {
    test('gives it a line of its own, and one to go on writing in', () {
      final controller = QuillController.basic();
      controller.document.insert(0, 'Vorlesung');
      controller.updateSelection(
        const TextSelection.collapsed(offset: 9),
        ChangeSource.local,
      );

      insertTable(controller, roomInCells: 20);

      final lines = controller.document.root.children.toList();
      expect(
        lines.first.toPlainText().trim(),
        'Vorlesung',
        reason: 'what was already written stays on its own line',
      );
      expect(
        (lines[1] as Line).childCount,
        1,
        reason: 'a table has its line to itself, or Quill lays it out inline',
      );
      expect(TableEmbed.isOne(tableIn(controller.document).json), isFalse);
      expect(tableIn(controller.document).columns, TableData.defaultColumns);
      expect(
        lines.length,
        greaterThanOrEqualTo(3),
        reason: 'and there is a line after it to go on writing in',
      );
    });

    test('keeps a new table inside the page', () {
      final controller = QuillController.basic();
      insertTable(controller, roomInCells: 5);

      final table = tableIn(controller.document);
      expect(
        table.widthAt(1),
        lessThanOrEqualTo(5),
        reason: 'a table wider than the page would be cut off at the edge',
      );
    });
  });
}
