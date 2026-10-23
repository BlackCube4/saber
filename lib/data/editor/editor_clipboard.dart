import 'package:flutter/foundation.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:sbn/has_size.dart';

/// Holds what was cut or copied from a note, so that it can be pasted
/// again, including onto a different page.
///
/// This is Saber's own clipboard rather than the system one: strokes and
/// images are kept as objects, so pasting is exact and doesn't depend on
/// a serialization format. It is not shared with other apps.
abstract class EditorClipboard {
  static List<Stroke> _strokes = const [];
  static List<EditorImage> _images = const [];

  /// Notifies when the clipboard fills up or is emptied, so that the
  /// paste button can appear and disappear.
  static final hasContent = ValueNotifier(false);

  static bool get isEmpty => _strokes.isEmpty && _images.isEmpty;

  /// Puts copies of [strokes] and [images] on the clipboard.
  ///
  /// Copies are taken straight away so that later edits to the originals,
  /// or deleting them, don't change what gets pasted.
  static void write({
    required Iterable<Stroke> strokes,
    required Iterable<EditorImage> images,
  }) {
    _strokes = [for (final stroke in strokes) stroke.copy()];
    _images = [for (final image in images) image.copy()];
    hasContent.value = !isEmpty;
  }

  /// Fresh copies of the clipboard's contents, moved onto [pageIndex].
  ///
  /// The clipboard keeps its contents, so the same thing can be pasted
  /// more than once.
  static ({List<Stroke> strokes, List<EditorImage> images}) read({
    required int pageIndex,
    required HasSize page,
    required int Function() nextImageId,
  }) => (
    strokes: [
      for (final stroke in _strokes)
        stroke.copy()
          ..pageIndex = pageIndex
          ..page = page,
    ],
    images: [
      for (final image in _images)
        image.copy()
          ..pageIndex = pageIndex
          ..id = nextImageId(),
    ],
  );

  static void clear() {
    _strokes = const [];
    _images = const [];
    hasContent.value = false;
  }
}
