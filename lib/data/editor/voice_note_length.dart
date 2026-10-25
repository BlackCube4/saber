import 'dart:io';
import 'dart:typed_data';

/// Reads how long a recording is out of the file itself.
///
/// Asking an audio player would mean opening one for every voice note
/// on the page — a pipeline onto the sound card each — and a player
/// only reports the length once it has been handed the file anyway.
/// The length is wanted before anything is played, and page previews
/// draw these players too, so it is read from the container instead.
///
/// Returns null for a file this can't make sense of, in which case the
/// player falls back to the length it is told once playback starts.
Future<Duration?> voiceNoteLength(String path) async {
  final file = File(path);
  if (!file.existsSync()) return null;

  final handle = await file.open();
  try {
    return await mp4Length(
      size: await handle.length(),
      read: (at, length) async {
        await handle.setPosition(at);
        return handle.read(length);
      },
    );
  } on FileSystemException {
    return null;
  } finally {
    await handle.close();
  }
}

/// How long the recording in an MP4 file lasts, from its movie header.
///
/// Voice notes are written as m4a, which is MP4: a tree of boxes, each
/// one a length and a four-letter name followed by its contents. The
/// length lives in the `mvhd` box inside `moov`, as a count of ticks
/// and how many of them go in a second.
///
/// [read] hands back the bytes at a position, which lets this walk a
/// long recording without reading all of it.
Future<Duration?> mp4Length({
  required int size,
  required Future<Uint8List> Function(int at, int length) read,
}) async {
  /// Walks the boxes between [at] and [end], descending into `moov`.
  Future<Duration?> walk(int at, int end) async {
    while (at + 8 <= end) {
      final header = await read(at, 8);
      if (header.length < 8) return null;
      final numbers = ByteData.sublistView(header);

      var length = numbers.getUint32(0);
      var contentsAt = at + 8;
      if (length == 1) {
        // A box too big for 32 bits says so, and gives its length as
        // the 64-bit number that follows the name.
        final large = await read(contentsAt, 8);
        if (large.length < 8) return null;
        length = ByteData.sublistView(large).getUint64(0);
        contentsAt += 8;
      } else if (length == 0) {
        // The last box in a file may leave its length out.
        length = end - at;
      }
      if (length < contentsAt - at) return null;

      final name = String.fromCharCodes(header, 4, 8);
      if (name == 'moov') {
        final found = await walk(contentsAt, at + length);
        if (found != null) return found;
      } else if (name == 'mvhd') {
        return _lengthFromMovieHeader(await read(contentsAt, 32));
      }

      at += length;
    }
    return null;
  }

  return walk(0, size);
}

/// The length an `mvhd` box describes, or null if it is cut short or
/// doesn't give one.
Duration? _lengthFromMovieHeader(Uint8List contents) {
  if (contents.length < 20) return null;
  final numbers = ByteData.sublistView(contents);

  // A version byte, then three bytes of flags, then two dates — eight
  // bytes each in version 1, four in version 0.
  final version = numbers.getUint8(0);
  final dates = version == 1 ? 16 : 8;
  if (contents.length < 4 + dates + (version == 1 ? 12 : 8)) return null;

  final ticksPerSecond = numbers.getUint32(4 + dates);
  final ticks = version == 1
      ? numbers.getUint64(8 + dates)
      : numbers.getUint32(8 + dates);
  if (ticksPerSecond == 0) return null;

  // A file of unknown length says so with all bits set, which a
  // 64-bit count comes back from as a negative number.
  if (ticks <= 0 || ticks == 0xFFFFFFFF) return null;

  return Duration(
    microseconds: (ticks * Duration.microsecondsPerSecond / ticksPerSecond)
        .round(),
  );
}
