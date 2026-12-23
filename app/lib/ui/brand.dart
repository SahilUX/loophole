// Loophole's brand: direction H (the sahilsaleem.com system) with amber as the one accent.
// Tokens, the two themes and the type scale. Components live in components.dart.
// Rules (docs/redesign-2026.md; sahilsaleem.com design.md 1e and 1f): #111 text on amber or lime, never white;
// amber is never text on white; primary buttons are ink; no colour per metric.
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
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

/// The colours a screen reads, resolved for light or dark (design.md 1f.0). Get them with `context.brand`.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({
    required this.ground,
    required this.ink,
    required this.mute,
    required this.fill,
    required this.raised,
    required this.line,
    required this.danger,
    required this.onDanger,
    required this.dangerTint,
    required this.focus,
    required this.scrim,
    required this.tint,
    required this.link,
  });

  final Color ground; // the page
  final Color ink; // text, chart lines, the primary button
  final Color
  mute; // secondary text, unselected tabs, section headings, chevrons
  final Color fill; // `surface`: fields, the segmented track, pressed rows, a switch's off track
  final Color raised; // sheets and dialogs, over a dimmed page
  final Color line; // chart grid lines only (lists have no dividers)
  final Color danger, onDanger, dangerTint;
  final Color focus; // the keyboard focus ring
  final Color scrim; // behind sheets and dialogs
  final Color tint; // the native bars' tint: amber where it reads (dark), ink where amber on white would not
  final Color link;

  Color get onInk => ground; // text on the primary button

  static const light = BrandColors(
    ground: Brand.white,
    ink: Brand.black,
    mute: Color(0xFF555555),
    fill: Color(0xFFF0F0F0),
    raised: Brand.white,
    line: Color(0xFFE2E2E2),
    danger: Color(0xFFC8102E),
    onDanger: Brand.white,
    dangerTint: Color(0xFFFDE2E7),
    focus: Brand.cobalt,
    scrim: Color(0x80000000), // public-ok: a colour (50% black), not a time
    tint: Brand.black,
    link: Brand.cobalt,
  );

  static const dark = BrandColors(
    ground: Brand.black,
    ink: Brand.white,
    mute: Color(0xFFBDBDBD),
    fill: Color(0xFF242424),
    raised: Color(0xFF1E1E1E),
    line: Color(0xFF2C2C2C),
    danger: Color(0xFFFF6B7D),
    onDanger: Brand.black,
    dangerTint: Color(0xFF4A1521),
    focus: Brand.lime,
    scrim: Color(0x99000000),
    tint: Brand.amber,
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
      raised: l(raised, other.raised),
      line: l(line, other.line),
      danger: l(danger, other.danger),
      onDanger: l(onDanger, other.onDanger),
      dangerTint: l(dangerTint, other.dangerTint),
      focus: l(focus, other.focus),
      scrim: l(scrim, other.scrim),
      tint: l(tint, other.tint),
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

  // The scale (design.md 1f.0; follows the phone's text size).
  static TextStyle title({Color? color}) =>
      display(44, color: color).copyWith(height: 0.95); // large title
  static TextStyle hero({Color? color}) =>
      display(96, color: color).copyWith(height: 0.85); // the one big number
  static TextStyle sheetTitle({Color? color}) => display(28, color: color);
  static TextStyle big({Color? color}) => display(38, color: color);
  static TextStyle barTitle({Color? color}) =>
      text(17, weight: FontWeight.w700, color: color, height: 1.2);
  static TextStyle section({Color? color}) => text(
    15,
    weight: FontWeight.w700,
    color: color,
    height: 1.2,
  ); // heading, muted
  static TextStyle rowTitle({Color? color}) =>
      text(17, weight: FontWeight.w700, color: color, height: 1.25); // name
  static TextStyle button({Color? color}) =>
      text(17, weight: FontWeight.w700, color: color, height: 1.0);
  static TextStyle action({Color? color}) =>
      text(16, weight: FontWeight.w600, color: color, height: 1.0);
  static TextStyle body({Color? color}) => text(16, color: color, height: 1.45);
  static TextStyle meta({Color? color}) => text(14, color: color); // detail
  static TextStyle label({Color? color, FontWeight weight = FontWeight.w600}) =>
      text(13, weight: weight, color: color, height: 1.2);
  static TextStyle tab({Color? color, bool selected = false}) => text(
    12,
    weight: selected ? FontWeight.w700 : FontWeight.w600,
    color: color,
    height: 1.0,
  );
}

ThemeData loopholeTheme(Brightness b) {
  final c = b == Brightness.dark ? BrandColors.dark : BrandColors.light;
  final scheme = ColorScheme(
    brightness: b,
    primary: c.ink,
    onPrimary: c.onInk,
    secondary: Brand.amber,
    onSecondary: Brand.onAccent,
    secondaryContainer: Brand.amber, // the navigation bar's selected pill
    onSecondaryContainer: Brand.onAccent,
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
    surfaceContainerHigh: c.raised,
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
    highlightColor: Colors.transparent,
    // Keyboard focus is the brand's 3-wide ring (FocusRing in components.dart), not a grey wash.
    focusColor: Colors.transparent,
    hoverColor: Colors.transparent,
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    // Android's Material 3 top app bar (design.md 1f.3): ground, no tint, no lift when content scrolls under.
    appBarTheme: AppBarTheme(
      backgroundColor: c.ground,
      foregroundColor: c.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      // No titleTextStyle here: it would override both sizes of the large app bar's title. The bar's title
      // style comes from textTheme.titleLarge below, the large title's from headlineMedium.
      systemOverlayStyle: b == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    // Android's Material 3 navigation bar (1f.1): its own 64 by 32 pill, in amber.
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.ground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 80,
      indicatorColor: Brand.amber,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? Brand.onAccent : c.mute,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? Txt.tab(color: c.ink, selected: true)
            : Txt.tab(color: c.mute),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.ground,
      indicatorColor: Brand.amber,
      indicatorShape: const StadiumBorder(),
      selectedIconTheme: const IconThemeData(color: Brand.onAccent, size: 24),
      unselectedIconTheme: IconThemeData(color: c.mute, size: 24),
      selectedLabelTextStyle: Txt.tab(color: c.ink, selected: true),
      unselectedLabelTextStyle: Txt.tab(color: c.mute),
      labelType: NavigationRailLabelType.all,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.raised,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: c.scrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.raised,
      surfaceTintColor: Colors.transparent,
      barrierColor: c.scrim,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: Txt.sheetTitle(color: c.ink),
      contentTextStyle: Txt.body(color: c.mute),
    ),
    // The switch of 1f.10: a 52 by 32 track, a 24 thumb in both states, no outline.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Brand.onAccent : c.ink,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Brand.amber : c.fill,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackOutlineWidth: const WidgetStatePropertyAll(0),
      // An (invisible) icon keeps Material's thumb at its full 24 when off, as the brand switch draws it.
      thumbIcon: const WidgetStatePropertyAll(
        Icon(Icons.circle, color: Colors.transparent),
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Brand.amber,
      linearTrackColor: c.fill,
      circularTrackColor: Colors.transparent,
      linearMinHeight: 10,
      borderRadius: BorderRadius.circular(5),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.ink,
        textStyle: Txt.action(),
        minimumSize: const Size(48, 48),
        overlayColor: Colors.transparent,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.ink,
        overlayColor: Colors.transparent,
        minimumSize: const Size(48, 48),
      ),
    ),
    iconTheme: IconThemeData(color: c.ink),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.ink,
      contentTextStyle: Txt.body(color: c.onInk),
      behavior: SnackBarBehavior.floating,
    ),
    // iPhone and iPad: the native-style bars take only the tint and the type (1f.1, 1f.3).
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: b,
      primaryColor: c.tint,
      scaffoldBackgroundColor: c.ground,
      barBackgroundColor: c.ground.withValues(alpha: 0.86),
      textTheme: CupertinoTextThemeData(
        primaryColor: c.tint,
        textStyle: Txt.body(color: c.ink),
        navLargeTitleTextStyle: Txt.title(color: c.ink),
        navTitleTextStyle: Txt.barTitle(color: c.ink),
        navActionTextStyle: Txt.text(17, color: c.tint, height: 1.2),
        tabLabelTextStyle: Txt.tab(color: c.mute),
      ),
    ),
    extensions: [c],
  );
  return base.copyWith(
    textTheme: base.textTheme
        .apply(fontFamily: Txt.family, bodyColor: c.ink, displayColor: c.ink)
        .copyWith(
          // The Material large top app bar takes its two title sizes from these.
          headlineMedium: Txt.title(color: c.ink),
          titleLarge: Txt.barTitle(color: c.ink),
        ),
  );
}
