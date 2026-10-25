import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/editor/voice_note_length.dart';

/// One box of an MP4 file: a length, a four-letter name, contents.
Uint8List _box(String name, List<int> contents, {int? claimedLength}) {
  final out = BytesBuilder()
    ..add(_u32(claimedLength ?? contents.length + 8))
    ..add(name.codeUnits)
    ..add(contents);
  return out.toBytes();
}

List<int> _u32(int value) =>
    (ByteData(4)..setUint32(0, value)).buffer.asUint8List();
List<int> _u64(int value) =>
    (ByteData(8)..setUint64(0, value)).buffer.asUint8List();

/// A movie header saying how many [ticks] of [ticksPerSecond] the
/// recording lasts.
Uint8List _movieHeader({
  required int ticks,
  required int ticksPerSecond,
  int version = 0,
}) {
  final contents = BytesBuilder()
    ..addByte(version)
    ..add([0, 0, 0]);
  if (version == 1) {
    contents
      ..add(_u64(0)) // created
      ..add(_u64(0)) // changed
      ..add(_u32(ticksPerSecond))
      ..add(_u64(ticks));
  } else {
    contents
      ..add(_u32(0))
      ..add(_u32(0))
      ..add(_u32(ticksPerSecond))
      ..add(_u32(ticks));
  }
  // The rest of the box, which says nothing about the length.
  contents.add(List.filled(80, 0));
  return _box('mvhd', contents.toBytes());
}

/// Reads [bytes] the way the file would be read.
Future<Duration?> _lengthOf(Uint8List bytes) => mp4Length(
  size: bytes.length,
  read: (at, length) async =>
      Uint8List.sublistView(bytes, at, (at + length).clamp(at, bytes.length)),
);

void main() {
  group('Reading how long a recording is:', () {
    test('finds the length in the movie header', () async {
      final file = BytesBuilder()
        ..add(_box('ftyp', 'M4A isom'.codeUnits))
        ..add(
          _box('moov', _movieHeader(ticks: 44100 * 7, ticksPerSecond: 44100)),
        );

      expect(await _lengthOf(file.toBytes()), const Duration(seconds: 7));
    });

    test('reads a 64-bit header too', () async {
      final file = BytesBuilder()
        ..add(_box('ftyp', 'M4A isom'.codeUnits))
        ..add(
          _box(
            'moov',
            _movieHeader(ticks: 1000 * 90, ticksPerSecond: 1000, version: 1),
          ),
        );

      expect(await _lengthOf(file.toBytes()), const Duration(seconds: 90));
    });

    test('walks past boxes it has no use for', () async {
      final file = BytesBuilder()
        ..add(_box('ftyp', 'M4A isom'.codeUnits))
        ..add(_box('free', List.filled(1000, 7)))
        ..add(_box('mdat', List.filled(5000, 3)))
        ..add(_box('moov', _movieHeader(ticks: 60, ticksPerSecond: 60)));

      expect(await _lengthOf(file.toBytes()), const Duration(seconds: 1));
    });

    test('has no length for a file that gives none', () async {
      final noMovieHeader = BytesBuilder()
        ..add(_box('ftyp', 'M4A isom'.codeUnits))
        ..add(_box('mdat', List.filled(100, 0)));
      expect(await _lengthOf(noMovieHeader.toBytes()), isNull);

      // A recording still being written says it doesn't know yet.
      final unknown = BytesBuilder()
        ..add(
          _box('moov', _movieHeader(ticks: 0xFFFFFFFF, ticksPerSecond: 1000)),
        );
      expect(await _lengthOf(unknown.toBytes()), isNull);
    });

    test('stops instead of looping on a box that claims nothing', () async {
      // A length of zero means "to the end of the file", and anything
      // shorter than its own header is nonsense: either one must not
      // leave the walk standing still.
      final toTheEnd = _box('ftyp', 'M4A '.codeUnits, claimedLength: 0);
      expect(await _lengthOf(toTheEnd), isNull);

      final nonsense = _box('ftyp', 'M4A '.codeUnits, claimedLength: 4);
      expect(await _lengthOf(nonsense), isNull);
    });

    test('has no length for something that is not a recording', () async {
      expect(await _lengthOf(Uint8List.fromList('hello'.codeUnits)), isNull);
      expect(await voiceNoteLength('/nowhere/at/all.m4a'), isNull);
    });
  });
}
