import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/data/editor/page.dart';

void main() {
  group('Turning a page:', () {
    test('swaps portrait and landscape', () {
      final page = EditorPage();
      expect(page.size, EditorPage.defaultSize);

      page.rotate();
      expect(page.size.width, EditorPage.defaultHeight);
      expect(page.size.height, EditorPage.defaultWidth);
    });

    test('turning twice puts the page back', () {
      final page = EditorPage();
      final before = page.size;

      page
        ..rotate()
        ..rotate();

      expect(page.size, before, reason: 'rotating is its own undo');
    });

    test('tells its listeners', () {
      final page = EditorPage();
      var notified = 0;
      page.addListener(() => notified++);

      page.rotate();

      expect(notified, 1, reason: 'the canvas has to redraw at the new size');
    });

    test('is written to the file in its new shape', () {
      final page = EditorPage()..rotate();
      final json = page.toJson(OrderedAssetCache());

      expect(json['w'], EditorPage.defaultHeight);
      expect(json['h'], EditorPage.defaultWidth);
    });
  });
}
