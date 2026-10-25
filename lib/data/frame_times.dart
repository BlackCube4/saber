import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Prints the frames that took too long, in profile builds.
///
/// Saber draws at 60 frames a second where it can, so a frame has
/// about 16 milliseconds. A frame is in two halves: the work Dart does
/// to decide what the picture is (`build`) and the work the graphics
/// card does to put it on screen (`raster`). Which of the two is over
/// its budget says where to look, and nothing else does — a test can
/// count widgets, but it has no graphics card and its timings mean
/// nothing in absolute terms.
///
/// Run it with
///
///     flutter build linux --profile
///     build/linux/x64/profile/bundle/saber
///
/// and scroll through a heavy note. Nothing is printed while frames
/// are quick enough.
void reportSlowFrames({Duration budget = const Duration(milliseconds: 16)}) {
  if (!kProfileMode) return;

  SchedulerBinding.instance.addTimingsCallback((timings) {
    for (final frame in timings) {
      if (frame.totalSpan < budget) continue;
      // ignore: avoid_print
      print(
        'slow frame: ${_ms(frame.totalSpan)} '
        '(build ${_ms(frame.buildDuration)}, '
        'raster ${_ms(frame.rasterDuration)})',
      );
    }
  });
}

String _ms(Duration duration) =>
    '${(duration.inMicroseconds / 1000).toStringAsFixed(1)}ms';
