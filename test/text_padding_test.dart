import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/editor/text_padding.dart';

/// Applies what [TextPadding.caretFor] asks for, so a test can check the
/// document the user would end up with.
({String text, int caret}) _tap(String text, {required int row}) {
  final plan = TextPadding.caretFor(text, row: row);
  return (
    text: text.replaceRange(plan.insertAt, plan.insertAt, plan.insert),
    caret: plan.caret,
  );
}

void main() {
  group('Starting to type further down the page:', () {
    test('on an empty page, adds the rows in between', () {
      // Two newlines end rows 0 and 1, so the caret lands on row 2.
      final result = _tap('\n', row: 2);
      expect(result.text, '\n\n\n');
      expect(TextPadding.rowAt(result.text, result.caret), 2);
    });

    test('on a row that is already there, inserts nothing', () {
      final plan = TextPadding.caretFor('hello\n', row: 0);
      expect(plan.insert, isEmpty);
      expect(plan.caret, 0);
    });

    test('keeps what is already on the page', () {
      final result = _tap('one\n', row: 3);
      expect(result.text.split('\n').first, 'one');
      expect(TextPadding.rowAt(result.text, result.caret), 3);
    });

    test('puts the caret at the start of an existing row', () {
      final plan = TextPadding.caretFor('one\ntwo\n', row: 1);
      expect(plan.insert, isEmpty);
      expect(plan.caret, 4);
    });
  });

  group('Finding rows:', () {
    const page = 'top\n\n\n\nbottom\n';

    test('says which row an offset is on', () {
      expect(TextPadding.rowAt(page, 0), 0);
      expect(TextPadding.rowAt(page, 3), 0);
      expect(TextPadding.rowAt(page, 4), 1);
      expect(TextPadding.rowAt(page, 7), 4);
    });

    test('gives a row its bounds', () {
      final bounds = TextPadding.rowBounds(page, 4)!;
      expect(page.substring(bounds.start, bounds.end), 'bottom');
    });

    test('has no bounds for a row that is not there', () {
      expect(TextPadding.rowBounds(page, 9), isNull);
    });
  });

  group('Blank rows available to use up:', () {
    const page = 'top\n\n\n\nbottom\n';

    test('offers the empty rows that follow', () {
      final rows = TextPadding.blankRowsAfter(page, 3, 2);
      expect(rows, hasLength(2));
      for (final offset in rows) {
        expect(page[offset], '\n');
      }
    });

    test('offers no more than there are', () {
      expect(TextPadding.blankRowsAfter(page, 3, 10), hasLength(3));
    });

    test('stops at a row that holds something', () {
      expect(TextPadding.blankRowsAfter('top\nbottom\n', 3, 2), isEmpty);
    });

    test('stops at a row of spaces', () {
      expect(
        TextPadding.blankRowsAfter('top\n\n   x\n', 3, 2),
        hasLength(1),
        reason: 'the row with spaces places text sideways',
      );
    });
  });

  group('From a row on the page to a row in the document:', () {
    /// Pretends a paragraph needs a second row past 5 characters.
    int measure(int row, String paragraph) => paragraph.length > 5 ? 2 : 1;

    test('matches one to one while nothing wraps', () {
      const page = 'a\nb\nc\n';
      expect(TextPadding.rowForVisualRow(page, 0, measure), 0);
      expect(TextPadding.rowForVisualRow(page, 1, measure), 1);
      expect(TextPadding.rowForVisualRow(page, 2, measure), 2);
    });

    test('accounts for a paragraph that wraps', () {
      // Row 0 takes two rows on the page, so the page's row 2 is the
      // document's row 1.
      const page = 'aaaaaaaa\nb\nc\n';
      expect(TextPadding.rowForVisualRow(page, 0, measure), 0);
      expect(TextPadding.rowForVisualRow(page, 1, measure), 0);
      expect(TextPadding.rowForVisualRow(page, 2, measure), 1);
      expect(TextPadding.rowForVisualRow(page, 3, measure), 2);
    });

    test('counts every wrapped paragraph above', () {
      const page = 'aaaaaaaa\nbbbbbbbb\nc\n';
      expect(
        TextPadding.rowForVisualRow(page, 4, measure),
        2,
        reason: 'two paragraphs above take two rows each',
      );
    });

    test('empty space below the text maps one to one', () {
      const page = 'a\n';
      expect(TextPadding.rowForVisualRow(page, 5, measure), 5);
    });

    test('empty space below wrapped text keeps the offset', () {
      const page = 'aaaaaaaa\n';
      expect(
        TextPadding.rowForVisualRow(page, 5, measure),
        4,
        reason: 'the first paragraph already used two rows of the page',
      );
    });
  });
}
