import 'package:material_ui/material_ui.dart';

/// All colours and sizes of PassPlan (shared with TrimStab) live in this one file.
/// Screens never hard-code a colour or a font size.
///
/// Three palettes, after the ECDIS Day / Dusk / Night idea.
/// Accent = the teal of our maritime apps. Brass = focus ring and Pro tag only,
/// never body text.
enum LbPalette { day, dusk, night }

@immutable
class LbColors {
  final Color background, surface, border;
  final Color text, textSecondary, disabled;
  final Color accent, onAccent;

  /// Filled buttons and selected segments. Same as accent by day; a dark teal
  /// at night so a big button never lights up the bridge.
  final Color fill, onFill;
  final Color bar, onBar;
  final Color brass;
  final Color success, warning, error;
  const LbColors({
    required this.background,
    required this.surface,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.disabled,
    required this.accent,
    required this.onAccent,
    required this.fill,
    required this.onFill,
    required this.bar,
    required this.onBar,
    required this.brass,
    required this.success,
    required this.warning,
    required this.error,
  });
}

/// Sunlight on deck. Default on phones and tablets.
const lbDay = LbColors(
  background: Color(0xFFF2F4F7),
  surface: Color(0xFFFFFFFF),
  border: Color(0xFFD5DBE3),
  text: Color(0xFF0B1220),
  textSecondary: Color(0xFF3D4A5C),
  disabled: Color(0xFF6B7787),
  accent: Color(0xFF00695C),
  onAccent: Color(0xFFFFFFFF),
  fill: Color(0xFF00695C),
  onFill: Color(0xFFFFFFFF),
  bar: Color(0xFF00695C),
  onBar: Color(0xFFFFFFFF),
  brass: Color(0xFFA67A22),
  success: Color(0xFF1E7B4F),
  warning: Color(0xFF9A5200),
  error: Color(0xFFB3261E),
);

/// Office, bridge by day. Default on Windows.
const lbDusk = LbColors(
  background: Color(0xFF10151C),
  surface: Color(0xFF18202A),
  border: Color(0xFF2A3542),
  text: Color(0xFFEEF2F6),
  textSecondary: Color(0xFFB4BFCC),
  disabled: Color(0xFF7D8896),
  accent: Color(0xFF4DB6AC),
  onAccent: Color(0xFF0B1220),
  fill: Color(0xFF4DB6AC),
  onFill: Color(0xFF0B1220),
  bar: Color(0xFF00695C),
  onBar: Color(0xFFFFFFFF),
  brass: Color(0xFFD4A649),
  success: Color(0xFF4CC38A),
  warning: Color(0xFFF0A23B),
  error: Color(0xFFFF6B60),
);

/// Bridge at night. Pure black, no white, nothing brighter than the main text.
const lbNight = LbColors(
  background: Color(0xFF000000),
  surface: Color(0xFF0A0A0A),
  border: Color(0xFF262A2E),
  text: Color(0xFFA8B0B8),
  textSecondary: Color(0xFF7A848E),
  disabled: Color(0xFF5C656E),
  accent: Color(0xFF4F8F87),
  onAccent: Color(0xFF000000),
  fill: Color(0xFF1F3A37),
  onFill: Color(0xFFA8B0B8),
  bar: Color(0xFF000000),
  onBar: Color(0xFFA8B0B8),
  brass: Color(0xFFB8933F),
  success: Color(0xFF5E9E78),
  warning: Color(0xFFB08A4A),
  error: Color(0xFFC06A62),
);

LbColors lbColorsFor(LbPalette p) => switch (p) {
  LbPalette.day => lbDay,
  LbPalette.dusk => lbDusk,
  LbPalette.night => lbNight,
};

/// Minimum type sizes (logical pixels). Phone first, desktop second.
@immutable
class LbType {
  final double hero, input, section, body, label;
  const LbType({
    required this.hero,
    required this.input,
    required this.section,
    required this.body,
    required this.label,
  });
}

const lbTypePhone = LbType(
  hero: 44,
  input: 30,
  section: 20,
  body: 18,
  label: 15,
);
const lbTypeDesktop = LbType(
  hero: 40,
  input: 26,
  section: 18,
  body: 16,
  label: 14,
);

/// Spacing (8-point grid), corners, touch targets, motion.
abstract final class Lb {
  static const s1 = 8.0, s2 = 16.0, s3 = 24.0, s4 = 32.0, s5 = 40.0;
  static const cardPad = 20.0;
  static const radiusCard = 12.0, radiusInput = 10.0, radiusChip = 999.0;
  static const touch = 56.0, touchPrimary = 64.0;
  static const motion = Duration(milliseconds: 200);
  static const motionCurve = Curves.easeOut;

  /// Layout breakpoints (logical pixels).
  static const phoneMax = 600.0, tabletMax = 1024.0;

  static const fontSans = 'IBM Plex Sans';
  static const fontMono = 'IBM Plex Mono';
  static const tabular = [FontFeature.tabularFigures()];

  /// Decimals. Calculated drafts (corrected, perpendicular, mean, quarter
  /// mean), trim and hog/sag: 5. Observed drafts: 2, as read off the marks.
  static const calcDraftDecimals = 5;
  static const observedDraftDecimals = 2;
}

/// Extra tokens Material's ColorScheme has no slot for.
/// Read with `context.lb` (see theme.dart).
@immutable
class LbTheme extends ThemeExtension<LbTheme> {
  final LbPalette palette;
  final LbColors c;
  final LbType sizes;
  const LbTheme({required this.palette, required this.c, required this.sizes});

  @override
  LbTheme copyWith({LbPalette? palette, LbColors? c, LbType? sizes}) => LbTheme(
    palette: palette ?? this.palette,
    c: c ?? this.c,
    sizes: sizes ?? this.sizes,
  );

  @override
  LbTheme lerp(LbTheme? other, double t) =>
      (other == null || t < 0.5) ? this : other;
}
