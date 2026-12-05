import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Windows (and other desktops) get the desktop type sizes and Dusk by default.
bool get lbIsDesktop =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS);

LbPalette get lbDefaultPalette => lbIsDesktop ? LbPalette.dusk : LbPalette.day;

extension LbContext on BuildContext {
  LbTheme get lb => Theme.of(this).extension<LbTheme>()!;
}

/// Number style: tabular figures so decimals line up in columns.
TextStyle lbNum(TextStyle? base) =>
    (base ?? const TextStyle()).copyWith(fontFeatures: Lb.tabular);

ThemeData buildLbTheme(LbPalette palette, {bool? desktop}) {
  final c = lbColorsFor(palette);
  final t = (desktop ?? lbIsDesktop) ? lbTypeDesktop : lbTypePhone;
  final dark = palette != LbPalette.day;

  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.fill,
    onPrimaryContainer: c.onFill,
    secondary: c.accent,
    onSecondary: c.onAccent,
    tertiary: c.brass,
    onTertiary: c.onAccent,
    error: c.error,
    onError: c.onAccent,
    surface: c.background,
    onSurface: c.text,
    surfaceContainerLowest: c.background,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surface,
    surfaceContainerHighest: c.surface,
    onSurfaceVariant: c.textSecondary,
    outline: c.border,
    outlineVariant: c.border,
    surfaceTint: Colors.transparent,
    shadow: Colors.transparent,
  );

  TextStyle s(double size, {FontWeight w = FontWeight.w400, Color? color}) =>
      TextStyle(
        fontFamily: Lb.fontSans,
        fontSize: size,
        fontWeight: w,
        color: color ?? c.text,
        height: 1.3,
      );

  // Every slot is at least the label size: nothing smaller anywhere.
  final text = TextTheme(
    displayLarge: lbNum(s(t.hero + 12, w: FontWeight.w600)),
    displayMedium: lbNum(s(t.hero + 4, w: FontWeight.w600)),
    displaySmall: lbNum(s(t.hero, w: FontWeight.w600)), // result hero
    headlineLarge: lbNum(s(t.input + 2, w: FontWeight.w600)),
    headlineMedium: lbNum(s(t.input, w: FontWeight.w500)), // input values
    headlineSmall: s(t.section + 2, w: FontWeight.w600),
    titleLarge: s(t.section, w: FontWeight.w600), // section titles
    titleMedium: s(t.body, w: FontWeight.w500),
    titleSmall: s(t.label, w: FontWeight.w600),
    bodyLarge: s(t.body),
    bodyMedium: s(t.body),
    bodySmall: s(t.label, color: c.textSecondary),
    labelLarge: s(t.label + 1, w: FontWeight.w600),
    labelMedium: s(t.label, w: FontWeight.w500),
    labelSmall: s(t.label, w: FontWeight.w500),
  );

  final inputRadius = BorderRadius.circular(Lb.radiusInput);
  OutlineInputBorder ib(Color col, [double w = 1]) => OutlineInputBorder(
    borderRadius: inputRadius,
    borderSide: BorderSide(color: col, width: w),
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Lb.radiusInput),
  );
  const buttonMin = Size(Lb.touch, Lb.touch);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: Lb.fontSans,
    textTheme: text,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    focusColor: c.brass.withValues(alpha: 0.24),
    hoverColor: c.accent.withValues(alpha: 0.08),
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    extensions: [LbTheme(palette: palette, c: c, sizes: t)],
    appBarTheme: AppBarTheme(
      backgroundColor: c.bar,
      foregroundColor: c.onBar,
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: s(t.section, w: FontWeight.w600, color: c.onBar),
      shape: palette == LbPalette.night
          ? Border(bottom: BorderSide(color: c.border))
          : null,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Lb.radiusCard),
        side: BorderSide(color: c.border),
      ),
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Lb.s2,
        vertical: Lb.s2,
      ),
      border: ib(c.border),
      enabledBorder: ib(c.border),
      focusedBorder: ib(c.brass, 2), // brass focus ring
      errorBorder: ib(c.error, 2),
      focusedErrorBorder: ib(c.error, 2),
      disabledBorder: ib(c.border),
      labelStyle: s(t.label, color: c.textSecondary),
      // Material shrinks a floating label to 75 %; this keeps it at the label size.
      floatingLabelStyle: s(
        t.label / 0.75,
        w: FontWeight.w500,
        color: c.textSecondary,
      ),
      helperStyle: s(t.label, color: c.textSecondary),
      errorStyle: s(t.label, w: FontWeight.w500, color: c.error),
      suffixStyle: s(t.label, color: c.textSecondary),
      hintStyle: s(t.body, color: c.disabled),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: c.fill,
            foregroundColor: c.onFill,
            disabledBackgroundColor:
                Colors.transparent, // disabled text stays readable on the page
            disabledForegroundColor: c.disabled,
            minimumSize: const Size(Lb.touchPrimary, Lb.touchPrimary),
            padding: const EdgeInsets.symmetric(horizontal: Lb.s3),
            shape: buttonShape,
            textStyle: text.labelLarge,
            elevation: 0,
          ).copyWith(
            side: WidgetStateProperty.resolveWith(
              (st) => st.contains(WidgetState.disabled)
                  ? BorderSide(color: c.border)
                  : BorderSide.none,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.accent,
        disabledForegroundColor: c.disabled,
        side: BorderSide(color: c.border),
        minimumSize: buttonMin,
        padding: const EdgeInsets.symmetric(horizontal: Lb.s3),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accent,
        disabledForegroundColor: c.disabled,
        minimumSize: buttonMin,
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: buttonMin,
        foregroundColor: c.textSecondary,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.fill,
      foregroundColor: c.onFill,
      elevation: 0,
      highlightElevation: 0,
      extendedTextStyle: text.labelLarge,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Lb.radiusCard),
      ),
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: Lb.touch,
      minVerticalPadding: Lb.s1 + 4,
      contentPadding: const EdgeInsets.symmetric(horizontal: Lb.cardPad),
      iconColor: c.accent,
      textColor: c.text,
      titleTextStyle: text.bodyLarge,
      subtitleTextStyle: text.bodySmall,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? c.onFill : c.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? c.fill : c.border,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: c.fill,
        selectedForegroundColor: c.onFill,
        foregroundColor: c.text,
        side: BorderSide(color: c.border),
        minimumSize: buttonMin,
        textStyle: text.labelLarge,
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.accent.withValues(alpha: 0.18),
      selectedIconTheme: IconThemeData(color: c.accent),
      unselectedIconTheme: IconThemeData(color: c.textSecondary),
      selectedLabelTextStyle: s(t.label, w: FontWeight.w600, color: c.accent),
      unselectedLabelTextStyle: s(t.label, color: c.textSecondary),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.accent.withValues(alpha: 0.18),
      height: Lb.touchPrimary + Lb.s2,
      labelTextStyle: WidgetStatePropertyAll(
        s(t.label, w: FontWeight.w500, color: c.text),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (st) => IconThemeData(
          color: st.contains(WidgetState.selected) ? c.accent : c.textSecondary,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Lb.radiusCard),
        side: BorderSide(color: c.border),
      ),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.fill,
      contentTextStyle: s(t.body, color: c.onFill),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Lb.radiusInput),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: s(t.label, color: c.background),
      decoration: BoxDecoration(
        color: c.text,
        borderRadius: BorderRadius.circular(6),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _QuietFade(),
        TargetPlatform.windows: _QuietFade(),
        TargetPlatform.linux: _QuietFade(),
        TargetPlatform.macOS: _QuietFade(),
        TargetPlatform.iOS: _QuietFade(),
      },
    ),
  );
}

/// 200 ms ease-out fade, no slide, no bounce. Instant when the OS asks for
/// reduced motion.
class _QuietFade extends PageTransitionsBuilder {
  const _QuietFade();
  @override
  Duration get transitionDuration => Lb.motion;
  @override
  Duration get reverseTransitionDuration => Lb.motion;
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Lb.motionCurve),
      child: child,
    );
  }
}
