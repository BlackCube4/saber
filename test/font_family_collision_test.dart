import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sbn/canvas_text_font.dart';
import 'package:sbn/font_fallbacks.dart';

/// These are bundled *and* named as fallbacks on purpose: they are what
/// the app falls back to when the system has nothing better. Neucha and
/// Dekko head the handwriting list, Atkinson the sans-serif one.
const _deliberatelyBoth = {'AtkinsonHyperlegibleNext', 'Neucha', 'Dekko'};

/// The font families declared in pubspec.yaml.
Set<String> _bundledFamilies() {
  final families = <String>{};
  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    final match = RegExp(r'^\s*- family:\s*(\S+)\s*$').firstMatch(line);
    if (match != null) families.add(match.group(1)!);
  }
  return families;
}

void main() {
  test('a bundled font does not take over a name meant for the system', () {
    final fallbacks = {
      ...saberSansSerifFontFallbacks,
      ...saberMonoFontFallbacks,
      ...saberHandwritingFontFallbacks,
    };

    final clashes = _bundledFamilies()
        .intersection(fallbacks)
        .difference(_deliberatelyBoth);

    expect(
      clashes,
      isEmpty,
      reason:
          'A family bundled under a name that is also in a fallback list '
          'changes what the System font setting resolves to, which moves '
          'the text off the page grid. Register it under another name.',
    );
  });

  test('every font offered in the picker is bundled or is the system one', () {
    final bundled = _bundledFamilies();
    for (final font in CanvasTextFont.values) {
      final family = font.fontFamily;
      if (family == null) continue; // the system font, by design
      expect(
        bundled,
        contains(family),
        reason: '${font.label} is offered but no such family is declared',
      );
    }
  });
}
