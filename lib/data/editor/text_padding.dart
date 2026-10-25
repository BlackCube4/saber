/// Places typed text where it was put on the page, using spaces.
///
/// A page holds a single flow of text. To let the user start typing
/// anywhere, the flow is padded with newlines and spaces up to that
/// point. Typing then *overwrites* that padding instead of pushing it
/// along, so text further to the right keeps its place until the two
/// actually meet.
abstract class TextPadding {
  /// What has to be inserted for a caret to sit on [row], and where the
  /// caret ends up afterwards.
  ///
  /// [text] is the document as plain text, which always ends in a
  /// newline. An empty [insert] means the row already exists.
  ///
  /// Only rows are made this way. Where a row starts horizontally is a
  /// property of the paragraph itself, see the indent handling in
  /// SaberQuillStyles: padding with spaces would only line up in a
  /// monospaced font.
  static ({int insertAt, String insert, int caret}) caretFor(
    String text, {
    required int row,
  }) {
    row = row < 0 ? 0 : row;

    final lines = text.split('\n');
    // The last entry is what follows the document's trailing newline,
    // which isn't a line the caret can sit on.
    final usableRows = lines.length - 1;

    if (row >= usableRows) {
      final endOfText = text.length - 1;
      final insert = '\n' * (row - usableRows + 1);
      return (
        insertAt: endOfText,
        insert: insert,
        caret: endOfText + insert.length,
      );
    }

    var lineStart = 0;
    for (var i = 0; i < row; i++) {
      lineStart += lines[i].length + 1;
    }
    return (insertAt: lineStart, insert: '', caret: lineStart);
  }

  /// Which row of the document the [visualRow]th row on the page belongs
  /// to.
  ///
  /// A paragraph that wraps takes more than one row on the page, so the
  /// two counts drift apart. [measure] says how many rows a paragraph
  /// takes once laid out. Rows past the end of the document map one to
  /// one, which is what makes tapping on empty space work.
  static int rowForVisualRow(
    String text,
    int visualRow,
    int Function(int row, String paragraph) measure,
  ) {
    if (visualRow <= 0) return 0;

    var visual = 0;
    var row = 0;
    while (true) {
      final bounds = rowBounds(text, row);
      if (bounds == null) {
        // Past the last row: the rest of the page is empty.
        return row + (visualRow - visual);
      }
      final rows = measure(row, text.substring(bounds.start, bounds.end));
      if (visual + rows > visualRow) return row;
      visual += rows;
      row++;
    }
  }

  /// Which row [offset] sits on.
  static int rowAt(String text, int offset) {
    var row = 0;
    for (var i = 0; i < offset && i < text.length; i++) {
      if (text[i] == '\n') row++;
    }
    return row;
  }

  /// Where [row] starts, and the offset of the newline that ends it.
  ///
  /// Returns null if the row isn't there.
  static ({int start, int end})? rowBounds(String text, int row) {
    var start = 0;
    for (var i = 0; i < row; i++) {
      final next = text.indexOf('\n', start);
      if (next < 0) return null;
      start = next + 1;
    }
    final end = text.indexOf('\n', start);
    if (end < 0) return null;
    return (start: start, end: end);
  }

  /// The newlines of up to [count] empty rows that follow [rowEnd].
  ///
  /// Only rows that are completely empty are offered: a row of spaces is
  /// placing text sideways. Stops at the first row that holds anything,
  /// and returns fewer than asked for when the gap isn't big enough.
  static List<int> blankRowsAfter(String text, int rowEnd, int count) {
    final found = <int>[];
    var cursor = rowEnd + 1;
    while (found.length < count && cursor <= text.length) {
      final next = text.indexOf('\n', cursor);
      if (next < 0) break;
      if (next == cursor) {
        found.add(next);
      } else {
        break;
      }
      cursor = next + 1;
    }
    return found;
  }

  /// The newline that a line break typed at [offset] can use up, so that
  /// text further down the page keeps its place, or null if there is none.
  ///
  /// Starting to type higher up a page normally shoves everything below
  /// it down. If there are blank rows in between — which is how a spot
  /// further down the page was reached in the first place — a new line
  /// can take one of those instead, and nothing below moves.
  ///
  /// Only completely empty rows are used up. A row holding spaces is
  /// placing something horizontally, and merging it away would shift that
  /// text sideways.
  static int? blankRowToUseUp(String text, int offset) {
    if (offset < 0 || offset > text.length) return null;
    final rowEnd = text.indexOf('\n', offset);
    if (rowEnd < 0) return null;
    final blankRows = blankRowsAfter(text, rowEnd, 1);
    if (blankRows.isEmpty) return null;

    // Only worth doing when something below would otherwise be pushed.
    final rest = text.substring(blankRows.first + 1);
    if (rest.trim().isEmpty) return null;
    return blankRows.first;
  }
}
