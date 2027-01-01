import 'package:material_ui/material_ui.dart';

import '../../features/reader/domain/reader_preferences.dart';
import '../../features/reader/domain/typography_profile.dart';

export '../widgets/sun_widgets.dart';

/// Global design tokens for "The Quiet Printed Book" aesthetic.
@immutable
class SunPalette extends ThemeExtension<SunPalette> {
  const SunPalette({
    required this.canvasWarm,
    required this.surfaceElevated,
    required this.surfacePaperWhite,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.accentInk,
    required this.divider,
    required this.isEInk,
    required this.brightness,
  });

  final Color canvasWarm;
  final Color surfaceElevated;
  final Color surfacePaperWhite;
  final Color ink;
  final Color inkMuted;
  final Color accent;
  final Color accentInk;
  final Color divider;
  final bool isEInk;
  final Brightness brightness;

  // Compatibility aliases used across screens.
  Color get canvas => canvasWarm;
  Color get surface => surfaceElevated;
  Color get surfaceRaised => surfacePaperWhite;
  Color get rule => divider;

  static const paper = SunPalette(
    canvasWarm: Color(0xFFF8F4EC),
    surfaceElevated: Color(0xFFEFE9DC),
    surfacePaperWhite: Color(0xFFFCF9F4),
    ink: Color(0xFF211D19),
    inkMuted: Color(0xFF766D62),
    accent: Color(0xFFA84426),
    accentInk: Color(0xFFFCF9F4),
    divider: Color(0xFFE4DCCF),
    isEInk: false,
    brightness: Brightness.light,
  );

  static const sepia = SunPalette(
    canvasWarm: Color(0xFFF0E4CE),
    surfaceElevated: Color(0xFFE5D6BA),
    surfacePaperWhite: Color(0xFFF6ECD9),
    ink: Color(0xFF2B2116),
    inkMuted: Color(0xFF75644E),
    accent: Color(0xFF9C3D21),
    accentInk: Color(0xFFF6ECD9),
    divider: Color(0xFFD9C9AD),
    isEInk: false,
    brightness: Brightness.light,
  );

  static const night = SunPalette(
    canvasWarm: Color(0xFF171614),
    surfaceElevated: Color(0xFF22201D),
    surfacePaperWhite: Color(0xFF1D1B18),
    ink: Color(0xFFD1CCC4),
    inkMuted: Color(0xFF8F887F),
    accent: Color(0xFFC86846),
    accentInk: Color(0xFF171614),
    divider: Color(0xFF2C2925),
    isEInk: false,
    brightness: Brightness.dark,
  );

  static const eInkLight = SunPalette(
    canvasWarm: Colors.white,
    surfaceElevated: Colors.white,
    surfacePaperWhite: Colors.white,
    ink: Colors.black,
    inkMuted: Colors.black,
    accent: Colors.black,
    accentInk: Colors.white,
    divider: Colors.black,
    isEInk: true,
    brightness: Brightness.light,
  );

  static const eInkDark = SunPalette(
    canvasWarm: Colors.black,
    surfaceElevated: Colors.black,
    surfacePaperWhite: Colors.black,
    ink: Colors.white,
    inkMuted: Colors.white,
    accent: Colors.white,
    accentInk: Colors.black,
    divider: Colors.white,
    isEInk: true,
    brightness: Brightness.dark,
  );

  // Legacy aliases.
  static const light = paper;
  static const dark = night;

  @override
  SunPalette copyWith({
    Color? canvasWarm,
    Color? surfaceElevated,
    Color? surfacePaperWhite,
    Color? ink,
    Color? inkMuted,
    Color? accent,
    Color? accentInk,
    Color? divider,
    bool? isEInk,
    Brightness? brightness,
  }) {
    return SunPalette(
      canvasWarm: canvasWarm ?? this.canvasWarm,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfacePaperWhite: surfacePaperWhite ?? this.surfacePaperWhite,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      divider: divider ?? this.divider,
      isEInk: isEInk ?? this.isEInk,
      brightness: brightness ?? this.brightness,
    );
  }

  @override
  SunPalette lerp(covariant SunPalette? other, double t) {
    if (other is! SunPalette) return this;
    return SunPalette(
      canvasWarm: Color.lerp(canvasWarm, other.canvasWarm, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfacePaperWhite:
          Color.lerp(surfacePaperWhite, other.surfacePaperWhite, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentInk: Color.lerp(accentInk, other.accentInk, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      isEInk: t < 0.5 ? isEInk : other.isEInk,
      brightness: t < 0.5 ? brightness : other.brightness,
    );
  }
}

extension SunPaletteContext on BuildContext {
  SunPalette get sunPalette =>
      Theme.of(this).extension<SunPalette>() ?? SunPalette.paper;
}

/// Editorial typography & Material theme factory synced to Paper / Sepia / Night / E-Ink.
class SunReaderTheme {
  static ThemeData paper() => _build(SunPalette.paper);
  static ThemeData sepia() => _build(SunPalette.sepia);
  static ThemeData night() => _build(SunPalette.night);
  static ThemeData eInk({bool dark = false}) =>
      _build(dark ? SunPalette.eInkDark : SunPalette.eInkLight);

  static ThemeData fromPreferences(ReaderPreferences prefs) {
    if (prefs.eInkMode) {
      return eInk(dark: prefs.themeMode == ReaderThemeMode.night);
    }
    return switch (prefs.themeMode) {
      ReaderThemeMode.paper => paper(),
      ReaderThemeMode.sepia => sepia(),
      ReaderThemeMode.night => night(),
    };
  }

  static TextStyle editorialTitle(
    SunPalette palette, {
    double size = 22,
    FontWeight weight = FontWeight.w600,
    double height = 1.2,
    double letterSpacing = -0.3,
    Color? color,
  }) =>
      TextStyle(
        fontFamily: 'serif',
        fontSize: size,
        height: height,
        letterSpacing: letterSpacing,
        fontWeight: weight,
        color: color ?? palette.ink,
      );

  static InputDecoration inputDecoration(
    SunPalette palette, {
    String? hintText,
    String? labelText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 12);
    return InputDecoration(
      hintText: hintText,
      labelText: labelText,
      hintStyle: TextStyle(fontSize: 13.5, color: palette.inkMuted),
      labelStyle: TextStyle(fontSize: 13, color: palette.inkMuted),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      isDense: true,
      filled: true,
      fillColor: palette.surfacePaperWhite,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: palette.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: palette.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(
          color: palette.isEInk ? palette.ink : palette.accent,
          width: 1.4,
        ),
      ),
    );
  }

  static ThemeData _build(SunPalette palette) {
    final isDark = palette.brightness == Brightness.dark;
    final sheetRadius = palette.isEInk
        ? BorderRadius.zero
        : const BorderRadius.vertical(top: Radius.circular(24));

    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      scaffoldBackgroundColor: palette.canvasWarm,
      splashFactory:
          palette.isEInk ? NoSplash.splashFactory : InkSparkle.splashFactory,
      highlightColor: palette.isEInk ? Colors.transparent : null,
      dividerColor: palette.divider,
      extensions: [palette],
      pageTransitionsTheme: palette.isEInk
          ? const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: _ZeroTransitionBuilder(),
                TargetPlatform.iOS: _ZeroTransitionBuilder(),
              },
            )
          : const PageTransitionsTheme(),
      colorScheme: ColorScheme(
        brightness: palette.brightness,
        primary: palette.accent,
        onPrimary: palette.accentInk,
        secondary: palette.ink,
        onSecondary: palette.canvasWarm,
        error: palette.accent,
        onError: palette.accentInk,
        surface: palette.surfacePaperWhite,
        onSurface: palette.ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvasWarm,
        foregroundColor: palette.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfacePaperWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: sheetRadius),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfacePaperWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 20),
          side: BorderSide(color: palette.divider),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surfacePaperWhite,
        surfaceTintColor: Colors.transparent,
        elevation: palette.isEInk ? 0 : 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 14),
          side: BorderSide(color: palette.divider),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 2.5,
        activeTrackColor: palette.accent,
        inactiveTrackColor: palette.divider,
        thumbColor: palette.isEInk ? palette.ink : palette.accent,
        overlayColor: palette.accent.withValues(alpha: isDark ? 0.16 : 0.12),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfacePaperWhite,
        hintStyle: TextStyle(color: palette.inkMuted),
        labelStyle: TextStyle(color: palette.inkMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 12),
          borderSide: BorderSide(color: palette.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 12),
          borderSide: BorderSide(color: palette.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 12),
          borderSide: BorderSide(
            color: palette.isEInk ? palette.ink : palette.accent,
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.accent;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(palette.accentInk),
        side: BorderSide(color: palette.inkMuted, width: 1.4),
      ),
    );
  }
}

class _ZeroTransitionBuilder extends PageTransitionsBuilder {
  const _ZeroTransitionBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      child;
}
