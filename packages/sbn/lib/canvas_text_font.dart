import 'package:sbn/font_fallbacks.dart';

/// The font used for typed text on the canvas.
///
/// Note that code blocks always use a monospace font,
/// regardless of this setting.
enum CanvasTextFont {
  /// Saber's original default: a handwriting-style font.
  neucha('Neucha', 'Neucha', saberHandwritingFontFallbacks),

  /// A second handwriting-style font, slightly more upright.
  dekko('Dekko', 'Dekko', saberHandwritingFontFallbacks),

  /// A sans-serif font designed for maximum legibility.
  atkinson(
    'Atkinson Hyperlegible',
    'AtkinsonHyperlegibleNext',
    saberSansSerifFontFallbacks,
  ),

  /// A monospace font.
  firaMono('Fira Mono', 'FiraMono', saberMonoFontFallbacks),

  /// Whatever sans-serif font the platform provides.
  system('System', null, saberSansSerifFontFallbacks),

  /// A monospace font designed for reading code, with a tall x-height.
  ///
  /// Appended at the end because [CanvasTextFont] values are persisted
  /// by their index, so inserting a value would change saved settings.
  jetBrainsMono('JetBrains Mono', 'JetBrainsMono', saberMonoFontFallbacks),

  /// A monospace font from Android, with a narrow, upright look.
  droidSansMono('Droid Sans Mono', 'DroidSansMono', saberMonoFontFallbacks),

  /// A monospace font with a tall x-height and slashed zeros.
  inconsolataLgc('Inconsolata LGC', 'InconsolataLGC', saberMonoFontFallbacks),

  /// Ubuntu's monospace font, rounder than the others.
  ubuntuMono('Ubuntu Mono', 'UbuntuMono', saberMonoFontFallbacks),

  /// Ubuntu's sans-serif font, for reading rather than for code.
  ///
  /// Registered as `UbuntuSans`, not `Ubuntu`: the sans-serif fallback
  /// list has an `Ubuntu` entry for a font installed on the system, and
  /// taking that name would change what [system] resolves to.
  ubuntu('Ubuntu', 'UbuntuSans', saberSansSerifFontFallbacks);

  new(this.label, this.fontFamily, this.fontFamilyFallback);

  /// The name shown in the settings UI.
  final String label;

  /// The font family to use, or null to let the platform decide.
  final String? fontFamily;

  final List<String> fontFamilyFallback;
}
