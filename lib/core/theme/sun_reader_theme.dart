import 'package:material_ui/material_ui.dart';

import '../../features/reader/domain/reader_preferences.dart';
import '../../features/reader/domain/typography_profile.dart';
import 'sun_palette.dart';

export '../widgets/sun_widgets.dart';
export 'sun_palette.dart';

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
