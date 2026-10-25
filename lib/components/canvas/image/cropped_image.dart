import 'package:flutter/widgets.dart';

/// Shows only [srcRect] of [child], scaled to fill the space it is
/// given.
///
/// [child] is laid out at [naturalSize], the whole image, and then
/// shifted so that the part to keep starts in the corner. What is left
/// over is cut off, and the result is stretched to the size the image
/// takes on the page.
class CroppedImage extends StatelessWidget {
  const new({
    super.key,
    required this.srcRect,
    required this.naturalSize,
    required this.child,
  });

  final Rect srcRect;
  final Size naturalSize;
  final Widget child;

  /// Whether [srcRect] leaves any of the image out.
  bool get _cropsAnything =>
      !srcRect.isEmpty &&
      !naturalSize.isEmpty &&
      srcRect != Offset.zero & naturalSize;

  @override
  Widget build(BuildContext context) {
    // An image that isn't cropped is left exactly as it was, so that
    // nothing about the usual case changes.
    if (!_cropsAnything) return child;

    return FittedBox(
      fit: BoxFit.fill,
      child: SizedBox.fromSize(
        size: srcRect.size,
        // The stack cuts off whatever falls outside the part to keep.
        child: Stack(
          children: [
            Positioned(
              left: -srcRect.left,
              top: -srcRect.top,
              width: naturalSize.width,
              height: naturalSize.height,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}
