import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/image/image_actions.dart';
import 'package:saber/components/canvas/image/image_cropping.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

/// What can be done with the image whose handles are showing.
///
/// Sits in the toolbar where a pen's thickness would be, so the options
/// are in reach without a dialog on top of the page.
class ImageBar extends StatelessWidget {
  const new({
    super.key,
    required this.image,
    required this.filePath,
    required this.setAsBackground,
    required this.redrawImage,
  });

  final EditorImage image;
  final String filePath;
  final ValueChanged<EditorImage> setAsBackground;
  final VoidCallback redrawImage;

  static ButtonStyle _style(BuildContext context) => TextButton.styleFrom(
    foregroundColor: ColorScheme.of(context).secondary,
    backgroundColor: Colors.transparent,
    shape: const CircleBorder(),
  );

  @override
  Widget build(BuildContext context) {
    final isCropped = ImageCropping.isCropped(image.srcRect, image.naturalSize);

    return ValueListenableBuilder(
      valueListenable: CanvasImage.croppingImage,
      builder: (context, croppingImage, _) {
        final isCropping = croppingImage == image;
        return Row(
          mainAxisAlignment: .center,
          children: [
            IconButton(
              onPressed: () =>
                  CanvasImage.croppingImage.value = isCropping ? null : image,
              style: _style(context),
              isSelected: isCropping,
              tooltip: t.editor.imageOptions.crop,
              icon: const AdaptiveIcon(
                icon: Icons.crop,
                cupertinoIcon: CupertinoIcons.crop,
              ),
            ),
            IconButton(
              onPressed: isCropped ? () => _uncrop(context) : null,
              style: _style(context),
              tooltip: t.editor.imageOptions.uncrop,
              icon: const AdaptiveIcon(
                icon: Icons.crop_free,
                cupertinoIcon: CupertinoIcons.fullscreen,
              ),
            ),
            IconButton(
              onPressed: stows.editorAutoInvert.value
                  ? () {
                      image.invertible = !image.invertible;
                      image.onMiscChange?.call();
                      redrawImage();
                    }
                  : null,
              style: _style(context),
              isSelected: image.invertible,
              tooltip: t.editor.imageOptions.invertible,
              icon: Icon(
                image.invertible
                    ? Icons.invert_colors
                    : Icons.invert_colors_off,
              ),
            ),
            IconButton(
              onPressed: () => downloadImage(
                context: context,
                filePath: filePath,
                image: image,
              ),
              style: _style(context),
              tooltip: t.editor.imageOptions.download,
              icon: const AdaptiveIcon(
                icon: Icons.download,
                cupertinoIcon: CupertinoIcons.arrow_down_circle_fill,
              ),
            ),
            IconButton(
              onPressed: () => setAsBackground(image),
              style: _style(context),
              tooltip: t.editor.imageOptions.setAsBackground,
              icon: const AdaptiveIcon(
                icon: Icons.wallpaper,
                cupertinoIcon: CupertinoIcons.photo_fill_on_rectangle_fill,
              ),
            ),
            IconButton(
              onPressed: () {
                image.onRestackImage?.call(image, forward: false);
                redrawImage();
              },
              style: _style(context),
              tooltip: t.editor.imageOptions.sendBackward,
              icon: const AdaptiveIcon(
                icon: Icons.flip_to_back,
                cupertinoIcon: CupertinoIcons.square_stack_3d_down_right,
              ),
            ),
            IconButton(
              onPressed: () {
                image.onRestackImage?.call(image, forward: true);
                redrawImage();
              },
              style: _style(context),
              tooltip: t.editor.imageOptions.bringForward,
              icon: const AdaptiveIcon(
                icon: Icons.flip_to_front,
                cupertinoIcon: CupertinoIcons.square_stack_3d_up,
              ),
            ),
            IconButton(
              onPressed: () {
                image.onDeleteImage?.call(image);
                redrawImage();
              },
              style: _style(context),
              tooltip: t.editor.imageOptions.delete,
              icon: const AdaptiveIcon(
                icon: Icons.delete,
                cupertinoIcon: CupertinoIcons.trash_fill,
              ),
            ),
          ],
        );
      },
    );
  }

  void _uncrop(BuildContext context) {
    final whole = ImageCropping.uncropped(
      srcRect: image.srcRect,
      dstRect: image.dstRect,
      naturalSize: image.naturalSize,
    );
    image.onMoveImage?.call(
      image,
      _delta(image.dstRect, whole.dstRect),
      _delta(image.srcRect, whole.srcRect),
    );
    image.srcRect = whole.srcRect;
    image.dstRect = whole.dstRect;
    redrawImage();
  }

  static Rect _delta(Rect from, Rect to) => Rect.fromLTRB(
    to.left - from.left,
    to.top - from.top,
    to.right - from.right,
    to.bottom - from.bottom,
  );
}
