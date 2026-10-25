import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:saber/components/canvas/quill/audio_player_chip.dart';

/// A voice note sitting in a page's text.
///
/// It lives in the text flow rather than floating over the page, so it
/// moves, copies and deletes with the words around it and can't end up
/// buried under something else.
class AudioEmbed extends Embeddable {
  const new(String source) : super(kType, source);

  static const kType = 'audio';

  /// Whether [value] is one of these.
  static bool isOne(Object? value) => value is Map && value.containsKey(kType);
}

/// Moves voice notes between how they are held while editing and how
/// they are written down.
///
/// While a note is open, an embed points at the recording's file. In
/// the file it points at the attachment's number instead, the same way
/// images do, so that the attachments can be renumbered, synced and
/// tidied up without the text knowing about any of it.
abstract class AudioSources {
  /// Walks [delta] and hands every voice note's source through
  /// [convert], returning a delta with the results in their place.
  ///
  /// The delta is left alone apart from that, so anything else in the
  /// text survives untouched.
  static List<dynamic> rewrite(
    List<dynamic> delta,
    Object? Function(Object? source) convert,
  ) {
    return [
      for (final op in delta)
        if (op is Map && AudioEmbed.isOne(op['insert']))
          // Rebuilt as String-keyed maps on purpose: what comes back
          // out of a file is keyed by dynamic, and a spread would keep
          // it that way, which Quill then refuses to read.
          <String, dynamic>{
            ...Map<String, dynamic>.from(op),
            'insert': <String, dynamic>{
              ...Map<String, dynamic>.from(op['insert'] as Map),
              AudioEmbed.kType: convert(
                (op['insert'] as Map)[AudioEmbed.kType],
              ),
            },
          }
        else
          op,
    ];
  }

  /// Where the attachment numbered [source] is kept, for a note at
  /// [sbnPath].
  ///
  /// [sbnPath] is the note's path without its extension, as the rest
  /// of the loading code passes it around; the attachments sit beside
  /// the note file itself, so the extension goes back on here. This is
  /// what images do too.
  static String? fileFor(
    Object? source, {
    required String sbnPath,
    required String extension,
  }) {
    final index = source is int ? source : int.tryParse('$source');
    if (index == null) return null;
    return '$sbnPath$extension.$index';
  }
}

/// Draws an [AudioEmbed] as a small player in the line.
class AudioEmbedBuilder extends EmbedBuilder {
  const new({
    required this.lineHeight,
    required this.gridOffset,
    required this.roomAboveTheBaseline,
  });

  /// One cell of the page's grid.
  final int lineHeight;

  /// How far below the top of a line of writing the grid's own line
  /// falls.
  ///
  /// The text sits in a box exactly one cell tall, but that box starts
  /// at the padding above the first line rather than on a line of the
  /// grid, so the two are offset against each other. See
  /// [gridOffsetInLine].
  final double gridOffset;

  /// How much of a line sits above the baseline its letters stand on.
  ///
  /// The player is drawn a whole cell tall, but it may only take this
  /// much room in the line: a placeholder reaching below the baseline
  /// makes the line taller, and every line after it would then be out
  /// of step with the grid. The rest is drawn as overhang.
  final double roomAboveTheBaseline;

  /// [gridOffset] for text laid out below [paddingAboveTheFirstLine].
  ///
  /// Lines are one [lineHeight] tall, so every line sits the same
  /// distance off the grid: whatever is left over of the padding above
  /// the first one.
  static double gridOffsetInLine({
    required double paddingAboveTheFirstLine,
    required int lineHeight,
  }) {
    final overshoot = paddingAboveTheFirstLine % lineHeight;
    return overshoot == 0 ? lineHeight.toDouble() : lineHeight - overshoot;
  }

  @override
  String get key => AudioEmbed.kType;

  @override
  bool get expanded => false;

  /// Stood on the baseline the letters stand on.
  ///
  /// This is the one alignment that lands somewhere this code can work
  /// out: it puts the player's own bottom edge on the baseline, while
  /// `top`, `middle` and `bottom` all leave it wherever the current
  /// font's ascent and descent happen to fall, and `baseline` goes by
  /// the baseline of the text *inside* the player, which also makes
  /// the line taller.
  @override
  WidgetSpan buildWidgetSpan(Widget widget) => WidgetSpan(
    alignment: PlaceholderAlignment.aboveBaseline,
    baseline: TextBaseline.alphabetic,
    child: widget,
  );

  /// Hangs [player] on the grid, where it belongs.
  ///
  /// Sitting on the baseline leaves the player wherever the letters of
  /// the current font happen to stand, which is not where the grid is
  /// drawn; the difference between the two is the shift. It is a shift
  /// in the painting only, and the player hangs out of a box no taller
  /// than the room above the baseline, so the line stays the height it
  /// would have been without it.
  @visibleForTesting
  Widget onTheGrid(Widget player) {
    final cell = lineHeight.toDouble();
    return Transform.translate(
      offset: Offset(0, gridOffset - roomAboveTheBaseline),
      child: SizedBox(
        width: AudioPlayerChip.widthFor(cell),
        height: roomAboveTheBaseline.clamp(0.0, cell),
        child: OverflowBox(
          minHeight: cell,
          maxHeight: cell,
          alignment: Alignment.bottomCenter,
          child: player,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, EmbedContext embedContext) => onTheGrid(
    AudioPlayerChip(
      source: '${embedContext.node.value.data}',
      height: lineHeight.toDouble(),
    ),
  );
}
