import 'dart:async';

import 'package:flutter/material.dart';
import 'package:saber/components/canvas/quill/audio_player_chip.dart';
import 'package:saber/i18n/strings.g.dart';

/// Shows that a voice note is being recorded, and for how long.
///
/// Without this the only sign of recording is the toolbar button, which
/// is easy to lose track of once you start writing again.
class RecordingBanner extends StatefulWidget {
  const new({super.key, required this.since, required this.onStop});

  /// When the recording started.
  final DateTime since;

  final VoidCallback onStop;

  @override
  State<RecordingBanner> createState() => _RecordingBannerState();
}

class _RecordingBannerState extends State<RecordingBanner> {
  Timer? _tick;
  var _blink = true;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() => _blink = !_blink);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final running = DateTime.now().difference(widget.since);

    return Material(
      elevation: 4,
      color: colorScheme.surface,
      borderRadius: const BorderRadius.all(Radius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedOpacity(
              opacity: _blink ? 1 : 0.2,
              duration: const Duration(milliseconds: 400),
              child: const Icon(Icons.circle, color: Colors.red, size: 12),
            ),
            const SizedBox(width: 10),
            Text(
              spokenLength(running),
              style: TextTheme.of(context).titleMedium,
            ),
            const SizedBox(width: 16),
            TextButton.icon(
              onPressed: widget.onStop,
              icon: const Icon(Icons.stop),
              label: Text(t.editor.toolbar.stopRecording),
            ),
          ],
        ),
      ),
    );
  }
}
