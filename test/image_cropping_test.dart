import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/image/image_cropping.dart';

/// A 200x100 image, shown whole, at double size on the page.
const _natural = Size(200, 100);
const _src = Rect.fromLTWH(0, 0, 200, 100);
const _dst = Rect.fromLTWH(50, 20, 400, 200);

void main() {
  group('Cropping an image:', () {
    test('dragging the left edge in takes that part away', () {
      final after = ImageCropping.drag(
        srcRect: _src,
        dstRect: _dst,
        naturalSize: _natural,
        handle: const Offset(-1, 0),
        delta: const Offset(80, 0),
      );

      expect(
        after.srcRect,
        const Rect.fromLTRB(40, 0, 200, 100),
        reason: '80 page units at double scale is 40 pixels of the image',
      );
      expect(after.dstRect.left, 130, reason: 'the cut edge moves in');
      expect(
        after.dstRect.right,
        _dst.right,
        reason: 'the far edge stays, so nothing on the page moves',
      );
    });

    test('what is left keeps the scale it had', () {
      final after = ImageCropping.drag(
        srcRect: _src,
        dstRect: _dst,
        naturalSize: _natural,
        handle: const Offset(1, 1),
        delta: const Offset(-100, -40),
      );

      expect(after.dstRect.width / after.srcRect.width, 2);
      expect(after.dstRect.height / after.srcRect.height, 2);
    });

    test('cannot crop past the opposite edge', () {
      final after = ImageCropping.drag(
        srcRect: _src,
        dstRect: _dst,
        naturalSize: _natural,
        handle: const Offset(-1, 0),
        delta: const Offset(10000, 0),
      );

      expect(after.srcRect.width, ImageCropping.minSrcSize);
      expect(after.srcRect.right, _src.right);
    });

    test('dragging back out gives the image back, but no more', () {
      const cropped = Rect.fromLTRB(40, 0, 200, 100);
      final after = ImageCropping.drag(
        srcRect: cropped,
        dstRect: const Rect.fromLTWH(130, 20, 320, 200),
        naturalSize: _natural,
        handle: const Offset(-1, 0),
        delta: const Offset(-10000, 0),
      );

      expect(after.srcRect, _src, reason: 'back to the whole image');
      expect(
        after.dstRect,
        _dst,
        reason: 'and back to the place it took before',
      );
    });

    test('a corner moves two edges at once', () {
      final after = ImageCropping.drag(
        srcRect: _src,
        dstRect: _dst,
        naturalSize: _natural,
        handle: const Offset(-1, -1),
        delta: const Offset(40, 20),
      );

      expect(after.srcRect, const Rect.fromLTRB(20, 10, 200, 100));
    });

    test('an edge handle leaves the other direction alone', () {
      final after = ImageCropping.drag(
        srcRect: _src,
        dstRect: _dst,
        naturalSize: _natural,
        handle: const Offset(0, 1),
        delta: const Offset(999, -40),
      );

      expect(after.srcRect.left, _src.left);
      expect(after.srcRect.right, _src.right);
      expect(after.srcRect.bottom, 80);
    });
  });

  group('Undoing a crop:', () {
    test('knows whether anything is cut off', () {
      expect(ImageCropping.isCropped(_src, _natural), isFalse);
      expect(
        ImageCropping.isCropped(const Rect.fromLTRB(40, 0, 200, 100), _natural),
        isTrue,
      );
    });

    test('puts the whole image back at the scale it is shown at', () {
      final after = ImageCropping.uncropped(
        srcRect: const Rect.fromLTRB(40, 10, 200, 100),
        dstRect: const Rect.fromLTWH(130, 40, 320, 180),
        naturalSize: _natural,
      );

      expect(after.srcRect, _src);
      expect(after.dstRect, _dst);
    });
  });
}
