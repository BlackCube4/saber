import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/flavor_config.dart';

Future<EditorImage> _image() async {
  FlavorConfig.setup();
  final coreInfo = EditorCoreInfo(filePath: '');
  return PngEditorImage(
    id: 0,
    extension: '.png',
    imageProvider: MemoryImage(
      await File('assets/icon/icon.png').readAsBytes(),
    ),
    pageIndex: 0,
    pageSize: EditorPage.defaultSize,
    onMoveImage: null,
    onDeleteImage: null,
    onMiscChange: null,
    assetCache: coreInfo.assetCache,
  );
}

void main() {
  test(
    'turning invertibility on or off tells whoever is showing the image',
    () async {
      final image = await _image();
      var told = 0;
      image.addListener(() => told++);

      image.invertible = !image.invertible;
      expect(
        told,
        1,
        reason: 'without this the change only shows after a reload or a drag',
      );

      image.invertible = image.invertible;
      expect(
        told,
        1,
        reason: 'setting it to what it already is changes nothing',
      );

      image.invertible = !image.invertible;
      expect(told, 2);
    },
  );
}
