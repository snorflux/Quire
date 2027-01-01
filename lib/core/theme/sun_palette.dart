import 'package:material_ui/material_ui.dart';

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
