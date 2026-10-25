import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:saber/data/editor/text_padding.dart';

/// A [QuillController] that keeps text further down the page in place.
///
/// A page holds one flow of text, and a spot further down it is reached
/// by padding the flow with blank rows. Writing above those rows would
/// normally push everything below along; instead, a blank row is used up
/// — whether the new row came from the user pressing enter or from a
/// line wrapping by itself. See [TextPadding].
class SaberQuillController extends QuillController {
  new({required super.document, required super.selection});

  /// How many rows the paragraph on a row takes once it is laid out
  /// on the page.
  ///
  /// Set by whatever is displaying the document, since only that knows
  /// how wide the page is and which font is in use. Without it, a line
  /// that wraps by itself pushes everything below it down, because the
  /// document gains no row that could be set against a blank one.
  ///
  /// The row is given as well as the text, because a line that holds
  /// a table is as tall as the table and its text says nothing about
  /// that.
  int Function(int row, String paragraph)? measureWrappedRows;

  factory basic() => SaberQuillController(
    document: Document(),
    selection: const TextSelection.collapsed(offset: 0),
  );

  @override
  void replaceText(
    int index,
    int len,
    Object? data,
    TextSelection? textSelection, {
    bool ignoreFocus = false,
    // ignore: experimental_member_use
    bool shouldNotifyListeners = true,
  }) {
    // Measured before the change, used after it.
    final text = document.toPlainText();
    final row = TextPadding.rowAt(text, index);
    final rowsBefore = _wrappedRows(text, row);
    final typedALineBreak = len == 0 && data == '\n';

    super.replaceText(
      index,
      len,
      data,
      textSelection,
      ignoreFocus: ignoreFocus,
      // ignore: experimental_member_use
      shouldNotifyListeners: shouldNotifyListeners,
    );

    _scheduleCompensation(
      row: row,
      rowsBefore: rowsBefore,
      typedALineBreak: typedALineBreak,
    );
  }

  /// What still has to be set against the blank rows below the edit.
  ({int row, int? rowsBefore, bool typedALineBreak})? _pending;

  /// Arranges for the rows below the edit to be put back where they were,
  /// once the frame the edit happened in is over.
  ///
  /// This has to wait. An edit arrives through the editor, which hands
  /// the change to the document and keeps its own copy of the text it
  /// expects to see. Changing anything else right then leaves the two
  /// with different ideas of how long the text is, and the next
  /// keystroke is applied at the wrong place — which is what filled the
  /// console with `Null check operator used on a null value`.
  void _scheduleCompensation({
    required int row,
    required int? rowsBefore,
    required bool typedALineBreak,
  }) {
    if (rowsBefore == null && !typedALineBreak) return;

    // Several edits in one frame: keep the first row count, since that
    // is what the whole frame has to be set against, but remember that
    // a line break came in.
    final alreadyScheduled = _pending != null;
    _pending = (
      row: alreadyScheduled ? _pending!.row : row,
      rowsBefore: alreadyScheduled ? _pending!.rowsBefore : rowsBefore,
      typedALineBreak: typedALineBreak || (_pending?.typedALineBreak ?? false),
    );
    if (alreadyScheduled) return;

    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final pending = _pending;
        _pending = null;
        if (pending == null) return;
        if (pending.typedALineBreak) {
          // The row that was just added split the paragraph, so there is
          // no wrapping left to compare against.
          _useUpBlankRowBelowCaret();
        } else {
          _keepRowsBelowInPlace(pending.row, pending.rowsBefore!);
        }
      })
      // A post-frame callback only runs if a frame is actually coming.
      ..ensureVisualUpdate();
  }

  /// How many rows the paragraph on [row] takes when laid out.
  int? _wrappedRows(String text, int row) {
    final measure = measureWrappedRows;
    if (measure == null) return null;
    final bounds = TextPadding.rowBounds(text, row);
    if (bounds == null) return null;
    return measure(row, text.substring(bounds.start, bounds.end));
  }

  /// Takes back one blank row below the caret, so that the row the user
  /// just added doesn't push the text further down the page along.
  ///
  /// Does nothing when the gap is used up, which is the same as two
  /// pieces of text meeting.
  void _useUpBlankRowBelowCaret() {
    final blankRow = TextPadding.blankRowToUseUp(
      document.toPlainText(),
      selection.baseOffset,
    );
    if (blankRow == null) return;
    document.compose(
      Delta()
        ..retain(blankRow)
        ..delete(1),
      ChangeSource.local,
    );
    _tellTheEditor();
  }

  /// Sets a line that wrapped by itself against the blank rows below it.
  ///
  /// Writing more into a paragraph until it wraps adds a row to the page
  /// without adding one to the document, which would shove everything
  /// below it down. Using up a blank row below cancels that out, and
  /// giving one back does the same when a paragraph shrinks again.
  ///
  /// Nothing happens when there is no gap left to take from: the text
  /// below then moves, which is the same as two pieces of text meeting.
  void _keepRowsBelowInPlace(int row, int rowsBefore) {
    final text = document.toPlainText();
    final rowsAfter = _wrappedRows(text, row);
    if (rowsAfter == null || rowsAfter == rowsBefore) return;

    final bounds = TextPadding.rowBounds(text, row);
    if (bounds == null) return;

    if (rowsAfter > rowsBefore) {
      final needed = rowsAfter - rowsBefore;
      final blankRows = TextPadding.blankRowsAfter(text, bounds.end, needed);
      if (blankRows.length < needed) return;

      final delta = Delta();
      var consumed = 0;
      for (final offset in blankRows) {
        delta
          ..retain(offset - consumed)
          ..delete(1);
        consumed = offset + 1;
      }
      document.compose(delta, ChangeSource.local);
    } else {
      document.compose(
        Delta()
          ..retain(bounds.end + 1)
          ..insert('\n' * (rowsBefore - rowsAfter)),
        ChangeSource.local,
      );
    }

    _tellTheEditor();
  }

  /// Reports a change made straight to the document.
  ///
  /// The caret itself doesn't move — only rows below it were touched —
  /// but the editor has to hear about the new text.
  void _tellTheEditor() {
    final caret = selection.baseOffset.clamp(0, document.length - 1);
    updateSelection(TextSelection.collapsed(offset: caret), ChangeSource.local);
  }
}
