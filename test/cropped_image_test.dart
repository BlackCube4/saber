import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/image/cropped_image.dart';

const _natural = Size(100, 100);

/// Four quarters in four colors, so a crop can be told apart from the
/// whole by the colors that come back.
Widget get _quarters => const Stack(
  children: [
    Positioned(
      left: 0,
      top: 0,
      width: 50,
      height: 50,
      child: ColoredBox(color: Color(0xFFFF0000)),
    ),
    Positioned(
      left: 50,
      top: 0,
      width: 50,
      height: 50,
      child: ColoredBox(color: Color(0xFF00FF00)),
    ),
    Positioned(
      left: 0,
      top: 50,
      width: 50,
      height: 50,
      child: ColoredBox(color: Color(0xFF0000FF)),
    ),
    Positioned(
      left: 50,
      top: 50,
      width: 50,
      height: 50,
      child: ColoredBox(color: Color(0xFFFFFF00)),
    ),
  ],
);

Future<Set<int>> _colorsShown(WidgetTester tester, Rect srcRect) async {
  final boundary = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: boundary,
        child: SizedBox(
          width: 40,
          height: 40,
          child: CroppedImage(
            srcRect: srcRect,
            naturalSize: _natural,
            child: _quarters,
          ),
        ),
      ),
    ),
  );

  late final Set<int> colors;
  await tester.runAsync(() async {
    final image =
        await (boundary.currentContext!.findRenderObject()
                as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    colors = {
      for (var i = 0; i < bytes!.lengthInBytes; i += 4)
        (bytes.getUint8(i) << 16) |
            (bytes.getUint8(i + 1) << 8) |
            bytes.getUint8(i + 2),
    };
  });
  return colors;
}

void main() {
  const red = 0xFF0000, green = 0x00FF00, blue = 0x0000FF, yellow = 0xFFFF00;

  testWidgets('without a crop, the whole image is shown', (tester) async {
    expect(
      await _colorsShown(tester, Offset.zero & _natural),
      containsAll([red, green, blue, yellow]),
    );
  });

  testWidgets('cropping to a corner shows only that corner', (tester) async {
    expect(await _colorsShown(tester, const Rect.fromLTWH(0, 0, 45, 45)), {
      red,
    }, reason: 'the top left quarter is red all over');
  });

  testWidgets('cropping to the far corner shows that one', (tester) async {
    expect(await _colorsShown(tester, const Rect.fromLTWH(55, 55, 45, 45)), {
      yellow,
    }, reason: 'the crop is taken from the right place, not just the size');
  });

  testWidgets('cropping to the right half drops the left one', (tester) async {
    final colors = await _colorsShown(
      tester,
      const Rect.fromLTWH(55, 0, 45, 100),
    );
    expect(colors, containsAll([green, yellow]));
    expect(colors, isNot(contains(red)));
    expect(colors, isNot(contains(blue)));
  });
}
