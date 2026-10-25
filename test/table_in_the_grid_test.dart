import 'dart:io';

import 'package:defer_pointer/defer_pointer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/canvas/quill/grid_lines.dart';
import 'package:saber/components/canvas/quill/table_block.dart';
import 'package:saber/components/canvas/quill/table_data.dart';
import 'package:sbn/canvas_background_pattern.dart';

/// Loads a font that can be written in, under its own name.
///
/// The font matters: the test font has metrics no real font shares,
/// and where the lines of a table land has to hold for all of them.
Future<void> _loadFont(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(File(path).readAsBytes().then(ByteData.sublistView));
  await loader.load();
}

/// The paragraph style the canvas uses, from SaberQuillStyles.
TextStyle _paragraphFor(double cell, String? family) => TextStyle(
  inherit: false,
  fontFamily: family,
  fontSize: cell * 0.7,
  height: 1 / 0.7,
  color: Colors.black,
);

/// Lays a table out where it would sit on a page, and reports where
/// its rows ended up relative to the top of the page — which is what
/// the grid is drawn from.
Future<({List<Rect> rows, List<Rect> cells})> _layOutATable(
  WidgetTester tester, {
  required TableData data,
  required int cell,
  String? family,
  int linesAbove = 0,
}) async {
  final pageKey = GlobalKey();
  final padding = InnerCanvas.quillPadding(CanvasBackgroundPattern.lined, cell);
  final style = _paragraphFor(cell.toDouble(), family);

  await tester.binding.setSurfaceSize(const Size(1400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: DeferredPointerHandler(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            key: pageKey,
            width: 1400,
            height: 900,
            child: Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Lines of writing, exactly as the editor lays them
                  // out, so the table starts where it really would.
                  for (var i = 0; i < linesAbove; i++)
                    Text('Zeile $i', style: style),
                  TableBlock(
                    data: data,
                    cell: cell.toDouble(),
                    lineThickness: 1,
                    focusParent: null,
                    gridOffset: gridOffsetInLine(
                      paddingAboveTheFirstLine: padding.top,
                      lineHeight: cell,
                    ),
                    textStyle: style,
                    readOnly: false,
                    onChanged: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Where each of [boxes] sits, measured from the top of the page —
  /// which is what the grid is drawn from.
  List<Rect> rectsOf(Finder boxes) => [
    for (final element in boxes.evaluate())
      (element.renderObject! as RenderBox).localToGlobal(
            Offset.zero,
            ancestor: tester.renderObject(find.byKey(pageKey)),
          ) &
          (element.renderObject! as RenderBox).size,
  ];

  // The rows are what has to meet the grid, so the rows are what is
  // measured. The table's own box is deliberately a few pixels off
  // it: the table is lifted onto the grid when it is painted, which
  // leaves the line it stands on the height it would be without it.
  return (
    rows: rectsOf(
      find.byElementPredicate(
        (element) => element.widget.runtimeType.toString() == '_RowOnTheGrid',
      ),
    ),
    cells: rectsOf(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_Cell',
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _loadFont('Neucha', 'assets/google_fonts/Neucha/Neucha-Regular.ttf');
    await _loadFont(
      'JetBrainsMono',
      'assets/google_fonts/JetBrains_Mono/JetBrainsMono.ttf',
    );
  });

  testWidgets('a table stands on the lines of the grid', (tester) async {
    for (final cell in const [40, 60]) {
      for (final family in const [null, 'Neucha', 'JetBrainsMono']) {
        for (final linesAbove in const [0, 3]) {
          final laidOut = await _layOutATable(
            tester,
            data: TableData.sized(columns: 2, rows: 3, columnWidth: 4),
            cell: cell,
            family: family,
            linesAbove: linesAbove,
          );
          final what =
              'at $cell with ${family ?? 'the default font'}, '
              '$linesAbove lines above';

          expect(laidOut.rows.length, 3, reason: 'three rows, $what');
          expect(laidOut.cells.length, 6, reason: 'of two cells each, $what');
          for (final row in laidOut.rows) {
            expect(
              row.top % cell,
              closeTo(0, 0.5),
              reason: 'every row starts on a line of the grid, $what',
            );
            expect(
              row.height,
              closeTo(cell, 0.5),
              reason: 'and is one cell tall while nothing wraps, $what',
            );
          }
          for (final written in laidOut.cells) {
            expect(
              written.top % cell,
              closeTo(0, 0.5),
              reason: 'and what is written in it starts there too, $what',
            );
          }
        }
      }
    }
  });

  testWidgets('a cell whose text wraps takes another whole cell', (
    tester,
  ) async {
    const cell = 40;
    final data = TableData.sized(columns: 2, rows: 2, columnWidth: 4)
      ..setCell(
        0,
        0,
        'ein Satz, der in diese schmale Spalte nicht auf einmal passt',
      );

    final laidOut = await _layOutATable(tester, data: data, cell: cell);

    final wrapped = laidOut.rows.first;
    expect(
      wrapped.height,
      greaterThan(cell * 1.5),
      reason: 'the text needs more than one line',
    );
    expect(
      wrapped.height % cell,
      closeTo(0, 0.5),
      reason: 'so the row grows by whole cells, keeping the grid',
    );
    expect(
      laidOut.rows.last.bottom % cell,
      closeTo(0, 0.5),
      reason: 'and the row below it still ends on a line',
    );
  });

  testWidgets('typing in a cell is kept, and tab moves to the next', (
    tester,
  ) async {
    const cell = 40;
    var changes = 0;
    final data = TableData.sized(columns: 2, rows: 2, columnWidth: 5);
    final padding = InnerCanvas.quillPadding(
      CanvasBackgroundPattern.lined,
      cell,
    );

    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: padding,
              child: TableBlock(
                data: data,
                cell: cell.toDouble(),
                lineThickness: 1,
                focusParent: null,
                gridOffset: gridOffsetInLine(
                  paddingAboveTheFirstLine: padding.top,
                  lineHeight: cell,
                ),
                textStyle: _paragraphFor(cell.toDouble(), null),
                readOnly: false,
                onChanged: () => changes++,
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      find.byType(TextField),
      findsNothing,
      reason: 'a table that is not being written in carries no text fields',
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();
    expect(
      find.byType(TextField),
      findsOneWidget,
      reason: 'the one field is lent to the cell being written in',
    );

    await tester.enterText(find.byType(TextField), 'Begriff');
    await tester.pumpAndSettle();
    expect(data.cellAt(0, 0), 'Begriff');
    expect(changes, greaterThan(0), reason: 'so that the note gets saved');

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bedeutung');
    await tester.pumpAndSettle();
    expect(
      data.cellAt(0, 1),
      'Bedeutung',
      reason: 'tab moves one cell to the right',
    );
    expect(find.byType(TextField), findsOneWidget, reason: 'still just one');

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zweite Zeile');
    await tester.pumpAndSettle();
    expect(
      data.cellAt(1, 0),
      'zweite Zeile',
      reason: 'and wraps round to the start of the next row',
    );
  });

  testWidgets('tab at the last cell adds a row', (tester) async {
    const cell = 40;
    final data = TableData.sized(columns: 2, rows: 1, columnWidth: 5);

    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: TableBlock(
              data: data,
              cell: cell.toDouble(),
              lineThickness: 1,
              focusParent: null,
              gridOffset: cell * 0.8,
              textStyle: _paragraphFor(cell.toDouble(), null),
              readOnly: false,
              onChanged: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 1)));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(
      data.rowCount,
      2,
      reason: 'a table grows as it is filled in, like everywhere else',
    );
    expect(
      find.byKey(TableBlock.cellKey(1, 0)),
      findsOneWidget,
      reason: 'and the new row is there to write in',
    );
  });

  testWidgets('is as tall as it measures without being laid out', (
    tester,
  ) async {
    // The editor has to know how far down the page the text after a
    // table starts before anything is drawn, so it measures the table
    // instead of asking it. If the two ever disagree, everything
    // below a table is out by a row or more — which is what put the
    // caret below the table when it was tapped.
    const cell = 40;
    for (final family in const [null, 'Neucha', 'JetBrainsMono']) {
      final data = TableData.sized(columns: 2, rows: 2, columnWidth: 4)
        ..setCell(0, 0, 'ein Satz, der in dieser schmalen Spalte umbricht')
        ..setCell(1, 1, 'kurz');
      final style = _paragraphFor(cell.toDouble(), family);

      final measured = data.heightInCells(
        (text, columnWidth) =>
            (TextPainter(
                  text: TextSpan(text: text.isEmpty ? ' ' : text, style: style),
                  textDirection: TextDirection.ltr,
                )..layout(
                  maxWidth: TableBlock.textWidthIn(
                    cell.toDouble(),
                    columnWidth,
                  ),
                ))
                .computeLineMetrics()
                .length,
      );

      final laidOut = await _layOutATable(
        tester,
        data: data,
        cell: cell,
        family: family,
      );
      final drawn = laidOut.rows.fold<double>(
        0,
        (sum, row) => sum + row.height,
      );

      expect(
        measured * cell,
        drawn,
        reason:
            'measured and drawn have to agree, with ${family ?? 'the '
                    'default font'}',
      );
    }
  });

  testWidgets('what is typed lands in the cell that was tapped', (
    tester,
  ) async {
    // Typed the way a keyboard types — into whatever is attached —
    // rather than by asking the field for the focus first, which is
    // what hid this: the one field kept its focus node as it moved
    // from cell to cell, so the second cell's field was built
    // already focused, never attached itself to the keyboard, and
    // swallowed everything typed into it.
    const cell = 40;
    final data = TableData.sized(columns: 2, rows: 2, columnWidth: 5);

    await tester.pumpWidget(
      MaterialApp(
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: TableBlock(
              data: data,
              cell: cell.toDouble(),
              lineThickness: 1,
              focusParent: null,
              gridOffset: cell * 0.8,
              textStyle: _paragraphFor(cell.toDouble(), null),
              readOnly: false,
              onChanged: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('eins');
    await tester.pumpAndSettle();
    expect(data.cellAt(0, 0), 'eins');

    await tester.tap(find.byKey(TableBlock.cellKey(0, 1)));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('zwei');
    await tester.pumpAndSettle();
    expect(data.cellAt(0, 1), 'zwei', reason: 'the cell that was tapped');
    expect(data.cellAt(0, 0), 'eins', reason: 'and the first one is untouched');

    await tester.tap(find.byKey(TableBlock.cellKey(1, 0)));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('drei');
    await tester.pumpAndSettle();
    expect(data.cellAt(1, 0), 'drei', reason: 'and again, a cell further on');
  });

  testWidgets('arrow keys walk the cell before they leave it', (tester) async {
    const cell = 40;
    final data = TableData.sized(columns: 1, rows: 2, columnWidth: 4)
      ..setCell(0, 0, 'ein Satz, der in dieser schmalen Spalte umbricht');

    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: TableBlock(
              data: data,
              cell: cell.toDouble(),
              lineThickness: 1,
              focusParent: null,
              gridOffset: cell * 0.8,
              textStyle: _paragraphFor(cell.toDouble(), null),
              readOnly: false,
              onChanged: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    field.controller!.selection = const TextSelection.collapsed(offset: 0);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      field.controller!.selection.baseOffset,
      greaterThan(0),
      reason: 'the caret has lines of its own to walk down through first',
    );

    field.controller!.selection = TextSelection.collapsed(
      offset: field.controller!.text.length,
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zweite');
    await tester.pumpAndSettle();
    expect(
      data.cellAt(1, 0),
      'zweite',
      reason: 'and from the end it leaves the cell',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      data.rowCount,
      2,
      reason:
          'an arrow key at the bottom adds no row — holding it down '
          'would otherwise add one after another',
    );
  });

  testWidgets('its lines are heavier than the paper is ruled', (tester) async {
    for (final ruled in const [1, 3, 5]) {
      expect(
        TableBlock.lineThicknessFor(ruled),
        greaterThan(ruled.toDouble()),
        reason: 'a table ruled as thinly as the page is lost in the pattern',
      );
    }
  });

  testWidgets('the controls under it add and remove rows', (tester) async {
    // They hang below the table, outside its own box, where a child
    // is not offered pointers in the normal way — and a tap on them
    // must not count as a tap outside the cell being written in,
    // which would take the focus and the controls away mid-tap.
    const cell = 40;
    final data = TableData.sized(columns: 2, rows: 2, columnWidth: 5);

    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(80),
              child: TableBlock(
                data: data,
                cell: cell.toDouble(),
                lineThickness: 1,
                focusParent: null,
                gridOffset: cell * 0.8,
                textStyle: _paragraphFor(cell.toDouble(), null),
                readOnly: false,
                onChanged: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(data.rowCount, 3, reason: 'a row was added');
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
      isTrue,
      reason: 'and the cell is still what is being written in',
    );

    await tester.tap(find.byIcon(Icons.remove).first);
    await tester.pumpAndSettle();
    expect(data.rowCount, 2, reason: 'and taken out again');

    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();
    expect(data.columns, 3, reason: 'the second pair works on columns');
  });

  testWidgets('a column edge can be dragged to another width', (tester) async {
    const cell = 40;
    final data = TableData.sized(columns: 2, rows: 1, columnWidth: 5);

    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: TableBlock(
              data: data,
              cell: cell.toDouble(),
              lineThickness: 1,
              focusParent: null,
              gridOffset: cell * 0.8,
              textStyle: _paragraphFor(cell.toDouble(), null),
              readOnly: false,
              onChanged: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();

    // The edge after the first column sits five cells in.
    final edges = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_ColumnEdge',
    );
    expect(edges, findsNWidgets(2), reason: 'one edge after each column');
    await tester.drag(edges.first, const Offset(2.0 * cell, 0));
    await tester.pumpAndSettle();

    expect(
      data.columnWidths.first,
      7,
      reason: 'dragged two cells wider, and snapped to the grid',
    );
  });

  testWidgets('a cell has nothing drawn round it by the theme', (tester) async {
    // Yaru, which Saber wears on Linux, gives text fields a rounded
    // outline through the theme rather than through the decoration.
    // Unless every border is named, that outline shows up as a
    // rounded box inside every square cell.
    const cell = 40;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: TableBlock(
              data: TableData.sized(columns: 1, rows: 1, columnWidth: 5),
              cell: cell.toDouble(),
              lineThickness: 1,
              focusParent: null,
              gridOffset: cell * 0.8,
              textStyle: _paragraphFor(cell.toDouble(), null),
              readOnly: false,
              onChanged: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(TableBlock.cellKey(0, 0)));
    await tester.pumpAndSettle();
    final decoration = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!;
    expect(decoration.enabledBorder, InputBorder.none);
    expect(decoration.focusedBorder, InputBorder.none);
    expect(decoration.border, InputBorder.none);
    expect(decoration.filled, isFalse);
  });

  testWidgets('a table in a preview has no text fields in it', (tester) async {
    // Page previews are drawn without an Overlay to put a selection
    // toolbar in, so a read only table shows its text plainly.
    const cell = 40;
    final data = TableData.sized(columns: 2, rows: 1, columnWidth: 5)
      ..setCell(0, 0, 'Begriff');

    await tester.pumpWidget(
      MaterialApp(
        home: DeferredPointerHandler(
          child: Align(
            alignment: Alignment.topLeft,
            child: TableBlock(
              data: data,
              cell: cell.toDouble(),
              lineThickness: 1,
              focusParent: null,
              gridOffset: cell * 0.8,
              textStyle: _paragraphFor(cell.toDouble(), null),
              readOnly: true,
              onChanged: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsNothing);
    expect(find.text('Begriff'), findsOneWidget);
  });
}
