import 'dart:io';

import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records voice notes and keeps them until they are saved into a note.
///
/// A recording is written to the app's own folder rather than to a
/// temporary one: it has to outlive the recording itself, since it is
/// only copied in beside the note when that note is next saved.
class VoiceNotes {
  new({AudioRecorder Function()? openRecorder})
    : _openRecorder = openRecorder ?? AudioRecorder.new;

  static final log = Logger('VoiceNotes');

  /// Opening a recorder reaches for the microphone through the
  /// platform, so it waits until something is actually recorded. An
  /// editor that is only ever written in never opens one.
  final AudioRecorder Function() _openRecorder;
  AudioRecorder? _recorder;

  /// Where the recording in progress is being written, if any.
  String? _recordingTo;
  String? get recordingTo => _recordingTo;
  bool get isRecording => _recordingTo != null;

  /// Starts recording, and says whether it got going.
  ///
  /// Returns false when there is no permission to listen, which is the
  /// usual reason for this to fail.
  Future<bool> start() async {
    if (isRecording) return true;
    final recorder = _recorder ??= _openRecorder();
    if (!await recorder.hasPermission()) {
      log.info('Not allowed to record audio');
      return false;
    }

    final directory = Directory(
      '${(await getApplicationSupportDirectory()).path}/voice_notes',
    );
    await directory.create(recursive: true);
    final path =
        '${directory.path}/${DateTime.now().millisecondsSinceEpoch}.m4a';

    await recorder.start(const RecordConfig(), path: path);
    _recordingTo = path;
    return true;
  }

  /// Stops recording and returns the file, or null if nothing came of
  /// it.
  Future<String?> stop() async {
    if (!isRecording) return null;
    _recordingTo = null;

    final path = await _recorder?.stop();
    if (path == null) return null;
    if (!File(path).existsSync()) {
      log.warning('Recording stopped but $path is not there');
      return null;
    }
    return path;
  }

  Future<void> dispose() async {
    if (isRecording) await stop();
    await _recorder?.dispose();
    _recorder = null;
  }
}
