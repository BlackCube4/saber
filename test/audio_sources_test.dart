import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/audio_embed.dart';

void main() {
  group('Moving a voice note between file and editor:', () {
    test('swaps the source of every voice note', () {
      final delta = [
        {'insert': 'before'},
        {
          'insert': {'audio': '/tmp/one.m4a'},
        },
        {'insert': 'between'},
        {
          'insert': {'audio': '/tmp/two.m4a'},
        },
        {'insert': '\n'},
      ];

      var next = 0;
      final written = AudioSources.rewrite(delta, (_) => next++);

      expect((written[1]['insert'] as Map)['audio'], 0);
      expect((written[3]['insert'] as Map)['audio'], 1);
    });

    test('leaves everything else alone', () {
      final delta = [
        {'insert': 'text'},
        {
          'insert': {'tab': ''},
        },
        {
          'insert': 'bold',
          'attributes': {'bold': true},
        },
        {'insert': '\n'},
      ];

      expect(
        AudioSources.rewrite(delta, (_) => 'changed'),
        delta,
        reason: 'only voice notes may be touched',
      );
    });

    test('keeps the attributes a voice note carries', () {
      final delta = [
        {
          'insert': {'audio': 'a'},
          'attributes': {'bold': true},
        },
      ];

      final written = AudioSources.rewrite(delta, (_) => 7);
      expect(written.single['attributes'], {'bold': true});
    });

    test('finds the attachment a number points at', () {
      expect(
        AudioSources.fileFor(2, sbnPath: '/notes/a', extension: '.sbn2'),
        '/notes/a.sbn2.2',
      );
    });

    test('has no file for something that is not a number', () {
      expect(
        AudioSources.fileFor('nonsense', sbnPath: '/a', extension: '.sbn2'),
        isNull,
      );
      expect(
        AudioSources.fileFor(null, sbnPath: '/a', extension: '.sbn2'),
        isNull,
      );
    });

    test('hands back maps Quill can read, whatever came in', () {
      // What a file gives back is keyed by dynamic, not by String. A
      // spread would keep that, and Document.fromJson then throws
      // "_Map<dynamic, dynamic> is not a subtype of Map<String,
      // dynamic>" — which is exactly what broke opening a note with a
      // voice note in it.
      final fromAFile = <dynamic>[
        <dynamic, dynamic>{
          'insert': <dynamic, dynamic>{'audio': 3},
        },
        <dynamic, dynamic>{'insert': 'text'},
      ];

      final rewritten = AudioSources.rewrite(fromAFile, (_) => '/a.m4a');

      expect(rewritten.first, isA<Map<String, dynamic>>());
      expect((rewritten.first as Map)['insert'], isA<Map<String, dynamic>>());
      expect((rewritten.first['insert'] as Map)['audio'], '/a.m4a');
    });
  });
}
