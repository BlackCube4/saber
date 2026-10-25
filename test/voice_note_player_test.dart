import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/audio_player_chip.dart';

void main() {
  group('Playback speed:', () {
    test('steps through the speeds and starts over', () {
      var speed = voiceNoteSpeeds.first;
      final seen = <double>[];
      for (var i = 0; i < voiceNoteSpeeds.length; i++) {
        speed = nextVoiceNoteSpeed(speed);
        seen.add(speed);
      }
      expect(seen.last, voiceNoteSpeeds.first, reason: 'it wraps round');
      expect(seen.toSet(), voiceNoteSpeeds.toSet());
    });

    test('starts over from a speed that is not one of ours', () {
      expect(nextVoiceNoteSpeed(3.7), voiceNoteSpeeds.first);
    });
  });

  group('Showing a length:', () {
    test('counts minutes and seconds', () {
      expect(spokenLength(Duration.zero), '0:00');
      expect(spokenLength(const Duration(seconds: 7)), '0:07');
      expect(spokenLength(const Duration(seconds: 75)), '1:15');
      expect(spokenLength(const Duration(minutes: 12, seconds: 5)), '12:05');
    });

    test('says so when the length is not known yet', () {
      expect(spokenLength(null), '--:--');
    });
  });

  testWidgets('draws without an overlay behind it', (tester) async {
    // A page preview has no Navigator, Overlay or Scaffold. The
    // material Slider needs an overlay for its value bubble, which
    // used to bring the whole preview down with
    // "No Overlay widget found".
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(),
          child: AudioPlayerChip(source: '/nowhere/none.m4a', height: 40),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(AudioPlayerChip), findsOne);
  });

  testWidgets('fits in one row of the page', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(),
          child: Align(
            alignment: Alignment.topLeft,
            child: AudioPlayerChip(source: '/nowhere/none.m4a', height: 40),
          ),
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(AudioPlayerChip)).height,
      40,
      reason: 'a voice note may not push the line it sits in taller',
    );
  });
}
