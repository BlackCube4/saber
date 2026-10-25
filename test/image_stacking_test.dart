import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/editor/page.dart';

/// An image that is only there to be put in order.
EditorImage _anImage(int id) => PngEditorImage(
  id: id,
  extension: '.png',
  imageProvider: const AssetImage('assets/images/undraw_sync.png'),
  pageIndex: 0,
  pageSize: null,
  onMoveImage: null,
  onDeleteImage: null,
  onMiscChange: null,
  assetCache: AssetCache(),
);

void main() {
  group('The order images are stacked in:', () {
    late EditorPage page;
    late List<EditorImage> images;

    setUp(() {
      images = [for (var i = 0; i < 3; i++) _anImage(i)];
      page = EditorPage()..images.addAll(images);
    });

    List<int> order() => [for (final image in page.images) image.id];

    test('a step forward puts an image over the one in front of it', () {
      expect(page.restackImage(images[0], forward: true), isTrue);
      expect(order(), [1, 0, 2]);
    });

    test('a step back puts it under the one behind it', () {
      expect(page.restackImage(images[2], forward: false), isTrue);
      expect(order(), [0, 2, 1]);
    });

    test('the front one has nowhere further to go', () {
      expect(page.restackImage(images[2], forward: true), isFalse);
      expect(order(), [0, 1, 2], reason: 'and nothing moved');
    });

    test('nor has the one at the back', () {
      expect(page.restackImage(images[0], forward: false), isFalse);
      expect(order(), [0, 1, 2]);
    });

    test('a step each way leaves everything as it was', () {
      page
        ..restackImage(images[0], forward: true)
        ..restackImage(images[0], forward: false);
      expect(order(), [0, 1, 2], reason: 'which is how undo takes it back');
    });

    test('an image that is not on the page is left alone', () {
      expect(page.restackImage(_anImage(9), forward: true), isFalse);
      expect(order(), [0, 1, 2]);
    });
  });
}
