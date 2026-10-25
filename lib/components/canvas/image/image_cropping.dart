import 'dart:math';

import 'package:flutter/painting.dart';

/// Works out what dragging one of an image's handles comes to while it
/// is being cropped.
///
/// Cropping takes away from the part of the image that is shown rather
/// than scaling it, so whatever is left keeps its place and its size on
/// the page and only the cut-off edge moves.
abstract class ImageCropping {
  /// How little of the image may be left, in pixels of the image.
  static const minSrcSize = 8.0;

  /// The shown part of the image and its place on the page, after
  /// dragging [handle] by [delta].
  ///
  /// [handle] is a sign vector, as the resize handles use: (-1, 0) is
  /// the left edge, (1, 1) the bottom right corner. [delta] is in page
  /// units, the same as [dstRect].
  ///
  /// Dragging inwards crops; dragging back out gives the image back, up
  /// to all of it.
  static ({Rect srcRect, Rect dstRect}) drag({
    required Rect srcRect,
    required Rect dstRect,
    required Size naturalSize,
    required Offset handle,
    required Offset delta,
  }) {
    if (srcRect.isEmpty || dstRect.isEmpty) {
      return (srcRect: srcRect, dstRect: dstRect);
    }

    // The page shows the cut-out at some scale, so a drag measured on
    // the page has to be converted back into pixels of the image.
    final scaleX = dstRect.width / srcRect.width;
    final scaleY = dstRect.height / srcRect.height;

    var left = srcRect.left;
    var top = srcRect.top;
    var right = srcRect.right;
    var bottom = srcRect.bottom;

    if (handle.dx < 0) {
      left = (left + delta.dx / scaleX).clamp(0, max(0, right - minSrcSize));
    } else if (handle.dx > 0) {
      right = (right + delta.dx / scaleX).clamp(
        min(left + minSrcSize, naturalSize.width),
        naturalSize.width,
      );
    }

    if (handle.dy < 0) {
      top = (top + delta.dy / scaleY).clamp(0, max(0, bottom - minSrcSize));
    } else if (handle.dy > 0) {
      bottom = (bottom + delta.dy / scaleY).clamp(
        min(top + minSrcSize, naturalSize.height),
        naturalSize.height,
      );
    }

    // The page follows what was cut away, so the rest doesn't move.
    return (
      srcRect: Rect.fromLTRB(left, top, right, bottom),
      dstRect: Rect.fromLTRB(
        dstRect.left + (left - srcRect.left) * scaleX,
        dstRect.top + (top - srcRect.top) * scaleY,
        dstRect.right + (right - srcRect.right) * scaleX,
        dstRect.bottom + (bottom - srcRect.bottom) * scaleY,
      ),
    );
  }

  /// Whether [srcRect] leaves anything of the image out.
  static bool isCropped(Rect srcRect, Size naturalSize) =>
      srcRect.left > 0 ||
      srcRect.top > 0 ||
      srcRect.right < naturalSize.width ||
      srcRect.bottom < naturalSize.height;

  /// The whole image again, and the place it would take on the page at
  /// the scale it is shown at now.
  static ({Rect srcRect, Rect dstRect}) uncropped({
    required Rect srcRect,
    required Rect dstRect,
    required Size naturalSize,
  }) {
    if (srcRect.isEmpty || dstRect.isEmpty) {
      return (srcRect: srcRect, dstRect: dstRect);
    }
    final scaleX = dstRect.width / srcRect.width;
    final scaleY = dstRect.height / srcRect.height;
    return (
      srcRect: Offset.zero & naturalSize,
      dstRect: Rect.fromLTRB(
        dstRect.left - srcRect.left * scaleX,
        dstRect.top - srcRect.top * scaleY,
        dstRect.right + (naturalSize.width - srcRect.right) * scaleX,
        dstRect.bottom + (naturalSize.height - srcRect.bottom) * scaleY,
      ),
    );
  }
}
