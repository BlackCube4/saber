import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';

/// A tab stop: a gap in a line that reaches to the next cell of the
/// page's grid.
///
/// A tab can't be an attribute of the paragraph, the way an indent is,
/// because that moves the whole line. It can't be spaces either, since
/// their width depends on the font. So it is a thing of its own in the
/// document, which measures the text before it and takes up whatever is
/// left to the next line of the grid.
class TabEmbed extends Embeddable {
  const new() : super(kType, '');

  static const kType = 'tab';
}

/// Where tabs land.
abstract class TabStops {
  /// How wide a tab starting at [x] has to be to reach the next cell.
  ///
  /// A tab on a cell boundary still moves a whole cell, so pressing it
  /// twice always gets you two cells further.
  static double widthAt(double x, double cell) {
    if (cell <= 0) return 0;
    return ((x / cell).floor() + 1) * cell - x;
  }

  /// How far into its line [node] sits.
  ///
  /// Measured by walking what comes before it, since a tab earlier in
  /// the line has a width of its own that depends on the same sum.
  /// [measure] gives the width of a piece of the line as laid out.
  static double offsetOf(
    Embed node, {
    required double cell,
    required double Function(Leaf leaf) measure,
  }) {
    final line = node.parent;
    if (line == null) return 0;

    var x = 0.0;
    for (final child in line.children) {
      if (identical(child, node)) break;
      if (child is! Leaf) continue;
      if (child is Embed && child.value.type == TabEmbed.kType) {
        x += widthAt(x, cell);
      } else {
        x += measure(child);
      }
    }
    return x;
  }
}

/// Puts a tab stop in at the caret when tab is pressed.
///
/// Returns null for anything else, which leaves the key to the editor.
KeyEventResult? handleTabKey(KeyEvent event, QuillController controller) {
  if (event is! KeyDownEvent) return null;
  if (event.logicalKey != LogicalKeyboardKey.tab) return null;
  if (HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isAltPressed ||
      HardwareKeyboard.instance.isMetaPressed) {
    return null;
  }

  final at = controller.selection.start;
  controller.replaceText(
    at,
    controller.selection.end - at,
    const TabEmbed(),
    TextSelection.collapsed(offset: at + 1),
  );
  return KeyEventResult.handled;
}

/// Draws a [TabEmbed] as the gap it stands for.
class TabEmbedBuilder extends EmbedBuilder {
  const new({required this.lineHeight});

  /// One cell of the page's grid.
  final int lineHeight;

  @override
  String get key => TabEmbed.kType;

  @override
  bool get expanded => false;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final cell = lineHeight.toDouble();
    final x = TabStops.offsetOf(
      embedContext.node,
      cell: cell,
      measure: (leaf) => _widthOf(leaf, embedContext.textStyle),
    );
    return gap(TabStops.widthAt(x, cell));
  }

  /// The gap itself, [width] across.
  ///
  /// It has no height on purpose. A tab stop is room in a line, not a
  /// thing standing in one: given a height of its own it counted as
  /// something to make room for, which made the line three pixels
  /// taller and dropped the writing in it by the same amount —
  /// measured, on every line with a tab in it.
  @visibleForTesting
  Widget gap(double width) => SizedBox(width: width);

  /// The width [leaf] takes once laid out, in the style it carries.
  static double _widthOf(Leaf leaf, TextStyle base) {
    final attributes = leaf.style.attributes;
    final style = base.copyWith(
      fontWeight: attributes.containsKey(Attribute.bold.key)
          ? FontWeight.bold
          : null,
      fontStyle: attributes.containsKey(Attribute.italic.key)
          ? FontStyle.italic
          : null,
    );
    return (TextPainter(
      text: TextSpan(text: leaf.toPlainText(), style: style),
      textDirection: TextDirection.ltr,
    )..layout()).width;
  }
}
