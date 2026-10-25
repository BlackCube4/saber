import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/canvas/quill/audio_embed.dart';
import 'package:saber/components/canvas/quill/audio_player_chip.dart';
import 'package:saber/components/canvas/quill/grid_lines.dart';
import 'package:sbn/canvas_background_pattern.dart';

/// Loads one of the fonts that can be written in, under its own name.
///
/// The font matters: where a placeholder lands in a line depends on
/// the ascent and descent of whatever is being typed, and the font the
/// tests use by default has metrics of its own that no real font
/// shares. Measuring with it would say nothing about the editor.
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

/// How far from the top of a line down to its baseline, as the canvas
/// works it out.
double _roomAboveTheBaseline(TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: 'x', style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  return painter.computeLineMetrics().first.ascent;
}

/// Lays out a page's worth of writing with a voice note in it, and
/// reports where the player ended up relative to the top of the page —
/// which is what the grid is drawn from.
Future<({double lineHeight, Rect player})> _layOutALine(
  WidgetTester tester, {
  required int cell,
  required String? family,
}) async {
  final pageKey = GlobalKey();
  final lineKey = GlobalKey();
  final playerKey = GlobalKey();
  final padding = InnerCanvas.quillPadding(CanvasBackgroundPattern.lined, cell);

  final builder = AudioEmbedBuilder(
    lineHeight: cell,
    gridOffset: gridOffsetInLine(
      paddingAboveTheFirstLine: padding.top,
      lineHeight: cell,
    ),
    roomAboveTheBaseline: _roomAboveTheBaseline(
      _paragraphFor(cell.toDouble(), family),
    ),
  );

  // Wide and tall enough that the player never wraps onto a line of
  // its own, which would be measuring the wrapping instead.
  await tester.binding.setSurfaceSize(const Size(3000, 600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            key: pageKey,
            width: 3000,
            height: 600,
            child: Padding(
              padding: padding,
              // Shrink-wrapped, so that what is measured is the line
              // itself and not the room a page leaves below it.
              child: Align(
                alignment: Alignment.topLeft,
                child: Text.rich(
                  key: lineKey,
                  TextSpan(
                    style: _paragraphFor(cell.toDouble(), family),
                    children: [
                      const TextSpan(text: 'Notiz '),
                      builder.buildWidgetSpan(
                        builder.onTheGrid(
                          AudioPlayerChip(
                            key: playerKey,
                            source: '/nowhere/none.m4a',
                            height: cell.toDouble(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  final page = tester.getRect(find.byKey(pageKey));
  return (
    lineHeight: tester.getRect(find.byKey(lineKey)).height,
    player: tester
        .getRect(find.byKey(playerKey))
        .translate(-page.left, -page.top),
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

  testWidgets('a voice note fills one cell of the grid', (tester) async {
    // Two line heights and two very different fonts: where the player
    // lands may not depend on either.
    for (final cell in const [40, 60]) {
      for (final family in const [null, 'Neucha', 'JetBrainsMono']) {
        final line = await _layOutALine(tester, cell: cell, family: family);
        final what = 'at $cell with ${family ?? 'the default font'}';

        expect(
          line.lineHeight,
          closeTo(cell, 0.5),
          reason:
              'a taller line would push everything below it off the grid, '
              '$what',
        );
        expect(
          line.player.height,
          closeTo(cell, 0.5),
          reason: 'a cell is what it has to fill, $what',
        );
        expect(
          line.player.top % cell,
          closeTo(0, 0.5),
          reason:
              'its top edge belongs on a line of the grid, not between '
              'two of them, $what',
        );
      }
    }
  });
}
