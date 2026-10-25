import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/file_manager/file_manager.dart';

/// Saves [image] somewhere of the user's choosing.
///
/// The name it is offered under is built from the note it came from, so
/// that images from different notes don't collide.
Future<void> downloadImage({
  required BuildContext context,
  required String filePath,
  required EditorImage image,
}) async {
  final filePathSanitized = filePath.replaceAll(RegExp(r'[^a-zA-Z\d]'), '_');
  final imageFileName = 'image$filePathSanitized${image.id}${image.extension}';
  final Uint8List bytes;
  switch (image) {
    case final PdfEditorImage image:
      bytes =
          image.pdfBytes ??
          await image.pdfFile?.readAsBytes() ??
          (throw ArgumentError.value(
            image,
            'image',
            'PDF image has no bytes or file',
          ));
    case final SvgEditorImage image:
      bytes = switch (image.svgLoader) {
        (final SvgStringLoader loader) => utf8.encode(loader.provideSvg(null)),
        (final SvgFileLoader loader) => await loader.file.readAsBytes(),
        (_) => throw ArgumentError.value(
          image.svgLoader,
          'svgLoader',
          'Unknown SVG loader type',
        ),
      };
    case final PngEditorImage image:
      if (image.imageProvider is MemoryImage) {
        bytes = (image.imageProvider as MemoryImage).bytes;
      } else if (image.imageProvider is FileImage) {
        bytes = await (image.imageProvider as FileImage).file.readAsBytes();
      } else {
        throw ArgumentError.value(
          image.imageProvider,
          'imageProvider',
          'Unknown image provider type',
        );
      }
  }
  if (!context.mounted) return;
  FileManager.exportFile(imageFileName, bytes, isImage: true, context: context);
}
