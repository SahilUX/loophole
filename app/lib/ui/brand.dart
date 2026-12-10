// Loophole's brand: direction H (the sahilsaleem.com system) with amber as the one accent.
// Tokens, the two themes and the type scale. Components live in components.dart.
// Rules (docs/redesign-2026.md and docs/redesign-2026/design.md): #111 text on amber or lime, never white;
// amber is never text on white; primary buttons are ink; no colour per metric.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class Brand {
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF111111);
  static const amber = Color(0xFFFFB000);
  static const lime = Color(0xFFC6E33A);
  static const cobalt = Color(0xFF1F35C9);
  static const pink = Color(0xFFFF2E88);
  static const onAccent = Color(0xFF111111); // text on amber or lime
}

/// The colours a screen reads, resolved for light or dark. Get them with `context.brand`.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({
    required this.ground,
    required this.ink,
    required this.mute,
    required this.fill,
    required this.line,
    required this.danger,
    required this.onDanger,
    required this.link,
  });

  final Color ground; // the page
  final Color ink; // text, chart lines, the primary button
  final Color mute; // secondary text
  final Color fill; // the quiet block: an alert, a sheet, a track
  final Color line; // hairline between list rows
  final Color danger, onDanger;
  final Color link;

  Color get onInk => ground; // text on the primary button

  static const light = BrandColors(
    ground: Brand.white,
    ink: Brand.black,
    mute: Color(0xFF555555),
    fill: Color(0xFFF0F0F0),
    line: Color(0xFFE2E2E2),
    danger: Color(0xFFC8102E),
    onDanger: Brand.white,
    link: Brand.cobalt,
  );

  static const dark = BrandColors(
    ground: Brand.black,
    ink: Brand.white,
    mute: Color(0xFFBDBDBD),
    fill: Color(0xFF1E1E1E),
    line: Color(0xFF2C2C2C),
    danger: Color(0xFFFF6B7D),
    onDanger: Brand.black,
    link: Brand.amber,
  );

  @override
  BrandColors copyWith() => this;

  @override
  BrandColors lerp(BrandColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return BrandColors(
      ground: l(ground, other.ground),
      ink: l(ink, other.ink),
      mute: l(mute, other.mute),
      fill: l(fill, other.fill),
      line: l(line, other.line),
      danger: l(danger, other.danger),
      onDanger: l(onDanger, other.onDanger),
      link: l(link, other.link),
    );
  }
}

extension BrandContext on BuildContext {
  BrandColors get brand => Theme.of(this).extension<BrandColors>()!;
}

/// Archivo, bundled (the app has no internet permission). Headings and big numbers use the 900 weight at
/// 62% width, set on the font's own axes; everything you read is Archivo at normal width.
abstract final class Txt {
  static const family = 'Archivo';

  static TextStyle display(double size, {Color? color}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: FontWeight.w900,
    fontVariations: const [
      FontVariation('wght', 900),
      FontVariation('wdth', 62),
    ],
    height: 1.0,
    letterSpacing: 0,
    color: color,
  );

  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.35,
  }) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
    height: height,
    color: color,
  );

  // The scale (sp, follows the phone's text size).
  static TextStyle title({Color? color}) => display(40, color: color);
  static TextStyle hero({Color? color}) => display(96, color: color);
  static TextStyle big({Color? color}) => display(38, color: color);
  static TextStyle section({Color? color}) =>
      text(20, weight: FontWeight.w800, color: color, height: 1.2);
  static TextStyle rowTitle({Color? color}) =>
      text(17, weight: FontWeight.w600, color: color, height: 1.25);
  static TextStyle body({Color? color}) => text(16, color: color);
  static TextStyle meta({Color? color}) => text(14, color: color);
}

ThemeData loopholeTheme(Brightness b) {
  final c = b == Brightness.dark ? BrandColors.dark : BrandColors.light;
  final scheme = ColorScheme(
    brightness: b,
    primary: c.ink,
    onPrimary: c.onInk,
    secondary: Brand.amber,
    onSecondary: Brand.onAccent,
    tertiary: Brand.amber,
    onTertiary: Brand.onAccent,
    error: c.danger,
    onError: c.onDanger,
    surface: c.ground,
    onSurface: c.ink,
    onSurfaceVariant: c.mute,
    outline: c.mute,
    outlineVariant: c.line,
    surfaceContainerLowest: c.ground,
    surfaceContainerLow: c.ground,
    surfaceContainer: c.fill,
    surfaceContainerHigh: c.fill,
    surfaceContainerHighest: c.fill,
    primaryContainer: Brand.amber,
    onPrimaryContainer: Brand.onAccent,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    fontFamily: Txt.family,
    scaffoldBackgroundColor: c.ground,
    canvasColor: c.ground,
    splashFactory: NoSplash.splashFactory,
    highlightColor: c.ink.withValues(alpha: 0.06),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: c.ground,
      foregroundColor: c.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: Txt.rowTitle(color: c.ink),
      systemOverlayStyle: b == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.ground,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: Colors.black.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.ground,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: Txt.text(22, weight: FontWeight.w800, color: c.ink),
      contentTextStyle: Txt.body(color: c.ink),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Brand.black : c.mute,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Brand.amber : c.fill,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Brand.amber : c.mute,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.ink,
      linearTrackColor: c.fill,
      circularTrackColor: Colors.transparent,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.ink,
        textStyle: Txt.text(16, weight: FontWeight.w700),
        minimumSize: const Size(48, 48),
      ),
    ),
    iconTheme: IconThemeData(color: c.ink),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.ink,
      contentTextStyle: Txt.body(color: c.onInk),
      behavior: SnackBarBehavior.floating,
    ),
    extensions: [c],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: Txt.family,
      bodyColor: c.ink,
      displayColor: c.ink,
    ),
  );
}
