import 'typography_profile.dart';

enum TapZoneAction {
  none,
  nextPage,
  previousPage,
  toggleChrome,
  toggleBookmark,
  toggleTts,
}

enum EdgeGestureAction {
  none,
  screenDimmer,
  warmFilterIntensity,
  fontSize,
}

enum PageTurnAnimation {
  curl,
  slide,
  none,
}

class ReaderPreferences {
  const ReaderPreferences({
    this.themeMode = ReaderThemeMode.paper,
    this.eInkMode = false,
    this.paperGrainEnabled = true,
    this.pageTurnAnimation = PageTurnAnimation.curl,
    this.hardwareAccelerationEnabled = true,
    this.warmFilterEnabled = false,
    this.warmFilterOpacity = 0.18,
    this.warmFilterColorArgb = 0xFFFFB74D,
    this.screenDimOpacity = 0.0,
    this.volumeKeysTurnPages = false,
    this.autoScrollSpeedPxPerSec = 0.0,
    this.pdfInvertColors = false,
    this.pdfZoomLock = false,
    this.leftEdgeAction = EdgeGestureAction.screenDimmer,
    this.rightEdgeAction = EdgeGestureAction.warmFilterIntensity,
    this.tapZoneGrid = defaultTapZoneGrid,
  });

  final ReaderThemeMode themeMode;
  final bool eInkMode;
  final bool paperGrainEnabled;
  final PageTurnAnimation pageTurnAnimation;
  final bool hardwareAccelerationEnabled;
  final bool warmFilterEnabled;
  final double warmFilterOpacity;
  final int warmFilterColorArgb;
  final double screenDimOpacity;
  final bool volumeKeysTurnPages;
  final double autoScrollSpeedPxPerSec;
  final bool pdfInvertColors;
  final bool pdfZoomLock;
  final EdgeGestureAction leftEdgeAction;
  final EdgeGestureAction rightEdgeAction;

  /// Row-major 3x3 tap-zone matrix (9 zones).
  final List<TapZoneAction> tapZoneGrid;

  static const List<TapZoneAction> defaultTapZoneGrid = [
    TapZoneAction.previousPage, TapZoneAction.toggleChrome, TapZoneAction.nextPage,
    TapZoneAction.previousPage, TapZoneAction.toggleChrome, TapZoneAction.nextPage,
    TapZoneAction.previousPage, TapZoneAction.toggleChrome, TapZoneAction.nextPage,
  ];

  ReaderPreferences copyWith({
    ReaderThemeMode? themeMode,
    bool? eInkMode,
    bool? paperGrainEnabled,
    PageTurnAnimation? pageTurnAnimation,
    bool? hardwareAccelerationEnabled,
    bool? warmFilterEnabled,
    double? warmFilterOpacity,
    int? warmFilterColorArgb,
    double? screenDimOpacity,
    bool? volumeKeysTurnPages,
    double? autoScrollSpeedPxPerSec,
    bool? pdfInvertColors,
    bool? pdfZoomLock,
    EdgeGestureAction? leftEdgeAction,
    EdgeGestureAction? rightEdgeAction,
    List<TapZoneAction>? tapZoneGrid,
  }) {
    return ReaderPreferences(
      themeMode: themeMode ?? this.themeMode,
      eInkMode: eInkMode ?? this.eInkMode,
      paperGrainEnabled: paperGrainEnabled ?? this.paperGrainEnabled,
      pageTurnAnimation: pageTurnAnimation ?? this.pageTurnAnimation,
      hardwareAccelerationEnabled:
          hardwareAccelerationEnabled ?? this.hardwareAccelerationEnabled,
      warmFilterEnabled: warmFilterEnabled ?? this.warmFilterEnabled,
      warmFilterOpacity: warmFilterOpacity ?? this.warmFilterOpacity,
      warmFilterColorArgb: warmFilterColorArgb ?? this.warmFilterColorArgb,
      screenDimOpacity: screenDimOpacity ?? this.screenDimOpacity,
      volumeKeysTurnPages: volumeKeysTurnPages ?? this.volumeKeysTurnPages,
      autoScrollSpeedPxPerSec:
          autoScrollSpeedPxPerSec ?? this.autoScrollSpeedPxPerSec,
      pdfInvertColors: pdfInvertColors ?? this.pdfInvertColors,
      pdfZoomLock: pdfZoomLock ?? this.pdfZoomLock,
      leftEdgeAction: leftEdgeAction ?? this.leftEdgeAction,
      rightEdgeAction: rightEdgeAction ?? this.rightEdgeAction,
      tapZoneGrid: tapZoneGrid ?? this.tapZoneGrid,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'eInkMode': eInkMode,
        'paperGrainEnabled': paperGrainEnabled,
        'pageTurnAnimation': pageTurnAnimation.name,
        'hardwareAccelerationEnabled': hardwareAccelerationEnabled,
        'warmFilterEnabled': warmFilterEnabled,
        'warmFilterOpacity': warmFilterOpacity,
        'warmFilterColorArgb': warmFilterColorArgb,
        'screenDimOpacity': screenDimOpacity,
        'volumeKeysTurnPages': volumeKeysTurnPages,
        'autoScrollSpeedPxPerSec': autoScrollSpeedPxPerSec,
        'pdfInvertColors': pdfInvertColors,
        'pdfZoomLock': pdfZoomLock,
        'leftEdgeAction': leftEdgeAction.name,
        'rightEdgeAction': rightEdgeAction.name,
        'tapZoneGrid': tapZoneGrid.map((e) => e.name).toList(growable: false),
      };

  factory ReaderPreferences.fromJson(Map<String, dynamic> json) {
    final rawGrid = (json['tapZoneGrid'] as List<dynamic>?)
            ?.whereType<String>()
            .map(TapZoneAction.values.byName)
            .toList(growable: false) ??
        defaultTapZoneGrid;
    return ReaderPreferences(
      themeMode: ReaderThemeMode.values.byName(
        json['themeMode'] as String? ?? ReaderThemeMode.paper.name,
      ),
      eInkMode: json['eInkMode'] as bool? ?? false,
      paperGrainEnabled: json['paperGrainEnabled'] as bool? ?? true,
      pageTurnAnimation: PageTurnAnimation.values.asNameMap()[
              json['pageTurnAnimation'] as String? ?? ''] ??
          PageTurnAnimation.curl,
      hardwareAccelerationEnabled:
          json['hardwareAccelerationEnabled'] as bool? ?? true,
      warmFilterEnabled: json['warmFilterEnabled'] as bool? ?? false,
      warmFilterOpacity: (json['warmFilterOpacity'] as num?)?.toDouble() ?? 0.18,
      warmFilterColorArgb: json['warmFilterColorArgb'] as int? ?? 0xFFFFB74D,
      screenDimOpacity: (json['screenDimOpacity'] as num?)?.toDouble() ?? 0.0,
      volumeKeysTurnPages: json['volumeKeysTurnPages'] as bool? ?? false,
      autoScrollSpeedPxPerSec:
          (json['autoScrollSpeedPxPerSec'] as num?)?.toDouble() ?? 0.0,
      pdfInvertColors: json['pdfInvertColors'] as bool? ?? false,
      pdfZoomLock: json['pdfZoomLock'] as bool? ?? false,
      leftEdgeAction: EdgeGestureAction.values.byName(
        json['leftEdgeAction'] as String? ?? EdgeGestureAction.screenDimmer.name,
      ),
      rightEdgeAction: EdgeGestureAction.values.byName(
        json['rightEdgeAction'] as String? ??
            EdgeGestureAction.warmFilterIntensity.name,
      ),
      tapZoneGrid: rawGrid.length == 9 ? rawGrid : defaultTapZoneGrid,
    );
  }
}
