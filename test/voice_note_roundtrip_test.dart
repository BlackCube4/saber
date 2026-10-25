import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/audio_embed.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';

/// The source of the one voice note in [coreInfo].
Object? _sourceIn(EditorCoreInfo coreInfo) {
  final delta = coreInfo.pages.first.quill.controller.document
      .toDelta()
      .toJson();
  final op = delta.firstWhere((op) => AudioEmbed.isOne(op['insert']));
  return (op['insert'] as Map)['audio'];
}

void main() {
  setUp(() {
    FlavorConfig.setup();
    FileManager.documentsDirectory = '/documents';
  });

  group('A voice note through a save and back:', () {
    EditorCoreInfo withAVoiceNote() {
      final coreInfo = EditorCoreInfo(filePath: '/lecture');
      final page = EditorPage();
      page.quill.controller.document.insert(
        0,
        const AudioEmbed('/recordings/42.m4a'),
      );
      coreInfo.pages.add(page);
      return coreInfo;
    }

    test('is written down as an attachment, not as a path', () {
      final (json, assets) = withAVoiceNote().toJson();
      final page = (json['z'] as List).first as Map;
      final op = (page['q'] as List).firstWhere(
        (op) => AudioEmbed.isOne(op['insert']),
      );

      expect(
        (op['insert'] as Map)['audio'],
        0,
        reason: 'the first attachment of the note',
      );
      expect(assets.length, 1);
    });

    test('comes back pointing at a file the system can open', () {
      final (json, _) = withAVoiceNote().toJson();

      final reread = EditorCoreInfo.fromJson(
        json,
        filePath: '/lecture',
        onlyFirstPage: false,
      );

      expect(
        _sourceIn(reread),
        '/documents/lecture.sbn2.0',
        reason:
            'Saber\'s own path for a note is not one the player can open; '
            'it has to be turned into a real one first',
      );
    });
  });
}
