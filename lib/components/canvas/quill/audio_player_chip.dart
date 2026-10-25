import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:saber/data/editor/voice_note_length.dart';
import 'package:saber/i18n/strings.g.dart';

/// How fast a voice note can be played back, in the order the button
/// steps through.
const voiceNoteSpeeds = [1.0, 1.5, 2.0];

/// The speed that follows [speed], wrapping round to the start.
double nextVoiceNoteSpeed(double speed) {
  final index = voiceNoteSpeeds.indexOf(speed);
  return voiceNoteSpeeds[(index + 1) % voiceNoteSpeeds.length];
}

/// A length as minutes and seconds, as a player shows it.
String spokenLength(Duration? length) {
  if (length == null) return '--:--';
  final seconds = length.inSeconds;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// Plays one voice note, with somewhere to scrub to and a speed to
/// listen at.
class AudioPlayerChip extends StatefulWidget {
  const new({super.key, required this.source, required this.height});

  /// The recording's file.
  final String source;

  /// How tall the player is: one cell of the page's grid, so that it
  /// closes off against a line above and below. See [AudioEmbedBuilder].
  final double height;

  /// How wide a player is in a row of [cell] high.
  static double widthFor(double cell) => cell * 12.2;

  @override
  State<AudioPlayerChip> createState() => _AudioPlayerChipState();
}

class _AudioPlayerChipState extends State<AudioPlayerChip> {
  @override
  void initState() {
    super.initState();
    _readLength();
  }

  /// Reads the length out of the file, so that it is showing before
  /// anything is played. See [voiceNoteLength].
  Future<void> _readLength() async {
    final missing = !File(widget.source).existsSync();
    final length = await voiceNoteLength(widget.source);
    if (!mounted) return;
    setState(() {
      _missing = missing;
      _length ??= length;
    });
  }

  AudioPlayer? _player;
  var _playing = false;
  var _speed = voiceNoteSpeeds.first;

  /// How far through the recording it is.
  ///
  /// A notifier rather than state: this changes ten times a second
  /// while something is playing, and only the bar and the time beside
  /// it have any use for it. Setting it as state would rebuild the
  /// whole player, icons and all, at the same rate.
  final _at = ValueNotifier(Duration.zero);
  Duration? _length;

  /// Set when the recording can't be played, which usually means the
  /// system has no codec for it.
  var _broken = false;

  /// Whether the recording's file is there at all. Looked at once,
  /// rather than on the way through every frame.
  var _missing = false;

  /// Opened on first use: a page full of voice notes shouldn't hold a
  /// player open for every one of them.
  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;

    final player = AudioPlayer()
      ..onPlayerStateChanged.listen((state) {
        if (mounted) setState(() => _playing = state == PlayerState.playing);
      })
      ..onDurationChanged.listen((length) {
        if (mounted) setState(() => _length = length);
      })
      ..onPositionChanged.listen((at) {
        // The last stretch of a recording arrives after it has
        // finished, which would undo the rewind below.
        if (_finished && at > Duration.zero) return;
        if (mounted) _at.value = at;
      })
      ..onPlayerComplete.listen((_) {
        _finished = true;
        if (mounted) _at.value = Duration.zero;
      });
    return _player = player;
  }

  Future<void> _guard(Future<void> Function(AudioPlayer player) act) async {
    try {
      await act(_ensurePlayer());
    } catch (_) {
      // Saying nothing would leave the player looking like it simply
      // does nothing, with the reason only in the console.
      if (!mounted) return;
      setState(() => _broken = true);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.editor.voiceNoteUnplayable)));
    }
  }

  var _prepared = false;

  /// Set once the recording has played to its end, and cleared when
  /// it is played or seeked again.
  ///
  /// The player rewinds itself at the end — see [_prepare] — but the
  /// last stretch of the recording is still on its way here when it
  /// does, and those late positions would leave the player reading as
  /// though it were still at the end.
  var _finished = false;

  /// Hands the recording to the player, which is what makes seeking
  /// and asking for the length possible.
  Future<void> _prepare(AudioPlayer player) async {
    if (_prepared) return;
    // Left to itself the player throws the recording away the moment
    // it reaches the end — that is what `release`, its default, means
    // — and every call after that returns without doing anything and
    // without saying so. Measured: the recording plays once and never
    // again, however often it is seeked or asked to play. Asked to
    // keep it, the player stops at the end and rewinds instead.
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(DeviceFileSource(widget.source));
    _prepared = true;
    final length = await player.getDuration();
    if (mounted && length != null) setState(() => _length = length);
  }

  Future<void> _toggle() => _guard((player) async {
    if (_playing) return player.pause();
    await _prepare(player);
    _finished = false;
    await player.setPlaybackRate(_speed);
    await player.resume();
  });

  Future<void> _seekTo(double seconds) => _guard((player) async {
    await _prepare(player);
    _finished = false;
    await player.seek(Duration(milliseconds: (seconds * 1000).round()));
  });

  Future<void> _stepSpeed() => _guard((player) async {
    final speed = nextVoiceNoteSpeed(_speed);
    setState(() => _speed = speed);
    await player.setPlaybackRate(speed);
  });

  @override
  void dispose() {
    _at.dispose();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final cell = widget.height;
    final missing = _broken || _missing;
    final length = _length;
    final canScrub = !missing && length != null && length > Duration.zero;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: cell * 0.1),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            colorScheme.primary.withValues(alpha: 0.22),
            colorScheme.surface,
          ),
          borderRadius: BorderRadius.all(Radius.circular(cell * 0.4)),
        ),
        child: SizedBox(
          height: cell,
          width: cell * 12,
          child: Row(
            children: [
              SizedBox(width: cell * 0.15),
              _Tappable(
                onTap: missing ? null : _toggle,
                size: cell * 0.85,
                child: Icon(
                  missing
                      ? Icons.error_outline
                      : _playing
                      ? Icons.pause
                      : Icons.play_arrow,
                  size: cell * 0.7,
                  color: colorScheme.primary,
                ),
              ),
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: _at,
                  builder: (context, at, _) => _ProgressBar(
                    played: canScrub
                        ? (at.inMilliseconds / length.inMilliseconds).clamp(
                            0.0,
                            1.0,
                          )
                        : 0.0,
                    color: colorScheme.primary,
                    thickness: cell * 0.16,
                    onSeek: canScrub
                        ? (fraction) =>
                              _seekTo(fraction * length.inMilliseconds / 1000)
                        : null,
                  ),
                ),
              ),
              SizedBox(width: cell * 0.3),
              ValueListenableBuilder(
                valueListenable: _at,
                builder: (context, at, _) => Text(
                  spokenLength(canScrub && at > Duration.zero ? at : length),
                  style: TextStyle(
                    fontSize: cell * 0.4,
                    height: 1,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              SizedBox(width: cell * 0.2),
              _Tappable(
                onTap: missing ? null : _stepSpeed,
                size: cell * 0.85,
                child: Text(
                  '${_speed.toString().replaceAll('.0', '')}\u00d7',
                  style: TextStyle(
                    fontSize: cell * 0.4,
                    height: 1,
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(width: cell * 0.1),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round target that doesn't need an [Overlay] behind it, unlike the
/// material buttons: a voice note is also drawn in page previews,
/// where there is no overlay to be had.
class _Tappable extends StatelessWidget {
  const new({required this.onTap, required this.size, required this.child});

  final VoidCallback? onTap;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: SizedBox.square(
      dimension: size,
      child: Center(child: child),
    ),
  );
}

/// How far through the recording is, and somewhere to scrub to.
class _ProgressBar extends StatelessWidget {
  const new({
    required this.played,
    required this.color,
    required this.thickness,
    required this.onSeek,
  });

  final double played;
  final Color color;
  final double thickness;
  final ValueChanged<double>? onSeek;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      void seekTo(Offset position) =>
          onSeek?.call((position.dx / constraints.maxWidth).clamp(0.0, 1.0));

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onSeek == null ? null : (d) => seekTo(d.localPosition),
        onHorizontalDragUpdate: onSeek == null
            ? null
            : (d) => seekTo(d.localPosition),
        child: SizedBox(
          height: thickness * 3,
          child: Center(
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: thickness,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.all(
                      Radius.circular(thickness / 2),
                    ),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: played,
                  child: Container(
                    height: thickness,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.all(
                        Radius.circular(thickness / 2),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
