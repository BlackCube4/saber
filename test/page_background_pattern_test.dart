import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:sbn/canvas_background_pattern.dart';

void main() {
  setUp(FlavorConfig.setup);

  group('A pattern of a page\'s own:', () {
    test('a page follows the document until it is given one', () {
      final page = EditorPage();
      expect(page.backgroundPattern, isNull);
    });

    test('survives being written out and read back', () {
      final coreInfo = EditorCoreInfo(filePath: 'test')
        ..backgroundPattern = CanvasBackgroundPattern.grid;
      coreInfo.pages.addAll([
        EditorPage(backgroundPattern: CanvasBackgroundPattern.none),
        EditorPage(),
      ]);

      final reread = EditorCoreInfo.fromJson(
        coreInfo.toJson().$1,
        filePath: 'test',
        onlyFirstPage: false,
      );

      expect(
        reread.pages[0].backgroundPattern,
        CanvasBackgroundPattern.none,
        reason: 'the page kept the pattern it was given',
      );
      expect(
        reread.pages[1].backgroundPattern,
        isNull,
        reason: 'and the other one still follows the document',
      );
      expect(reread.backgroundPattern, CanvasBackgroundPattern.grid);
    });

    test('takes no room in the file when a page does not have one', () {
      final page = EditorPage();
      expect(page.toJson(OrderedAssetCache()).containsKey('bp'), isFalse);
    });
  });
}
