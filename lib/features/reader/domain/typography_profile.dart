enum TextAlignmentMode { start, justify, left }

enum HyphenationMode { auto, none }

enum ReaderThemeMode { paper, sepia, night }

/// Granular typography & CSS override profile persisted per book or globally.
class TypographyProfile {
  const TypographyProfile({
    required this.id,
    required this.name,
    this.fontFamily = 'System',
    this.customFontPath,
    this.fontSizePt = 18.0,
    this.lineHeight = 1.45,
    this.paragraphSpacingEm = 0.6,
    this.textIndentEm = 1.2,
    this.horizontalMarginPx = 20.0,
    this.verticalMarginPx = 24.0,
    this.alignment = TextAlignmentMode.justify,
    this.hyphenation = HyphenationMode.auto,
    this.overridePublisherStyles = true,
    this.scrollMode = false,
    this.customCss = '',
    this.regexRules = const [],
  });

  final String id;
  final String name;
  final String fontFamily;
  final String? customFontPath;
  final double fontSizePt;
  final double lineHeight;
  final double paragraphSpacingEm;
  final double textIndentEm;
  final double horizontalMarginPx;
  final double verticalMarginPx;
  final TextAlignmentMode alignment;
  final HyphenationMode hyphenation;
  final bool overridePublisherStyles;
  final bool scrollMode;
  final String customCss;
  final List<RegexCleanupRule> regexRules;

  /// Readium relative font-size ratio (`18pt` = `1.0`).
  double get readiumFontScale => (fontSizePt / 18.0).clamp(0.55, 2.5);

  /// Readium normalized margin factor (`20px` = `1.0`).
  double get readiumPageMargins => (horizontalMarginPx / 20.0).clamp(0.25, 3.0);

  TypographyProfile copyWith({
    String? id,
    String? name,
    String? fontFamily,
    String? customFontPath,
    bool clearCustomFontPath = false,
    double? fontSizePt,
    double? lineHeight,
    double? paragraphSpacingEm,
    double? textIndentEm,
    double? horizontalMarginPx,
    double? verticalMarginPx,
    TextAlignmentMode? alignment,
    HyphenationMode? hyphenation,
    bool? overridePublisherStyles,
    bool? scrollMode,
    String? customCss,
    List<RegexCleanupRule>? regexRules,
  }) {
    return TypographyProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      fontFamily: fontFamily ?? this.fontFamily,
      customFontPath:
          clearCustomFontPath ? null : (customFontPath ?? this.customFontPath),
      fontSizePt: fontSizePt ?? this.fontSizePt,
      lineHeight: lineHeight ?? this.lineHeight,
      paragraphSpacingEm: paragraphSpacingEm ?? this.paragraphSpacingEm,
      textIndentEm: textIndentEm ?? this.textIndentEm,
      horizontalMarginPx: horizontalMarginPx ?? this.horizontalMarginPx,
      verticalMarginPx: verticalMarginPx ?? this.verticalMarginPx,
      alignment: alignment ?? this.alignment,
      hyphenation: hyphenation ?? this.hyphenation,
      overridePublisherStyles:
          overridePublisherStyles ?? this.overridePublisherStyles,
      scrollMode: scrollMode ?? this.scrollMode,
      customCss: customCss ?? this.customCss,
      regexRules: regexRules ?? this.regexRules,
    );
  }

  /// Generates forced user CSS injected into Readium when [overridePublisherStyles] is enabled.
  String buildUserCss() {
    final align = switch (alignment) {
      TextAlignmentMode.justify => 'justify',
      TextAlignmentMode.left => 'left',
      TextAlignmentMode.start => 'start',
    };
    final hyphens = hyphenation == HyphenationMode.auto ? 'auto' : 'none';
    final important = overridePublisherStyles ? ' !important' : '';
    final fontRule = switch (fontFamily) {
      'System' => '',
      'serif' || 'sans-serif' => 'font-family: $fontFamily$important;',
      _ => 'font-family: "$fontFamily", sans-serif$important;',
    };

    return '''
body, p, div, span, li {
  $fontRule
  line-height: $lineHeight$important;
  text-align: $align$important;
  hyphens: $hyphens$important;
  -webkit-hyphens: $hyphens$important;
}
p {
  margin-bottom: ${paragraphSpacingEm}em$important;
  text-indent: ${textIndentEm}em$important;
}
$customCss
''';
  }

  /// Applies enabled [regexRules] sequentially to [input].
  String applyRegexCleanup(String input) {
    var result = input;
    for (final rule in regexRules) {
      if (!rule.enabled || rule.pattern.isEmpty) continue;
      try {
        result = result.replaceAll(RegExp(rule.pattern), rule.replacement);
      } catch (_) {
        // Ignore invalid user regex without crashing reading/TTS.
      }
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'fontFamily': fontFamily,
        if (customFontPath != null) 'customFontPath': customFontPath,
        'fontSizePt': fontSizePt,
        'lineHeight': lineHeight,
        'paragraphSpacingEm': paragraphSpacingEm,
        'textIndentEm': textIndentEm,
        'horizontalMarginPx': horizontalMarginPx,
        'verticalMarginPx': verticalMarginPx,
        'alignment': alignment.name,
        'hyphenation': hyphenation.name,
        'overridePublisherStyles': overridePublisherStyles,
        'scrollMode': scrollMode,
        'customCss': customCss,
        'regexRules': regexRules.map((r) => r.toJson()).toList(growable: false),
      };

  factory TypographyProfile.fromJson(Map<String, dynamic> json) {
    final rawRules = (json['regexRules'] as List<dynamic>?) ?? const [];
    return TypographyProfile(
      id: json['id'] as String? ?? 'default',
      name: json['name'] as String? ?? 'Default',
      fontFamily: json['fontFamily'] as String? ?? 'System',
      customFontPath: json['customFontPath'] as String?,
      fontSizePt: (json['fontSizePt'] as num?)?.toDouble() ?? 18.0,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.45,
      paragraphSpacingEm:
          (json['paragraphSpacingEm'] as num?)?.toDouble() ?? 0.6,
      textIndentEm: (json['textIndentEm'] as num?)?.toDouble() ?? 1.2,
      horizontalMarginPx:
          (json['horizontalMarginPx'] as num?)?.toDouble() ?? 20.0,
      verticalMarginPx: (json['verticalMarginPx'] as num?)?.toDouble() ?? 24.0,
      alignment: TextAlignmentMode.values.byName(
        json['alignment'] as String? ?? TextAlignmentMode.justify.name,
      ),
      hyphenation: HyphenationMode.values.byName(
        json['hyphenation'] as String? ?? HyphenationMode.auto.name,
      ),
      overridePublisherStyles: json['overridePublisherStyles'] as bool? ?? true,
      scrollMode: json['scrollMode'] as bool? ?? false,
      customCss: json['customCss'] as String? ?? '',
      regexRules: rawRules
          .whereType<Map<String, dynamic>>()
          .map(RegexCleanupRule.fromJson)
          .toList(growable: false),
    );
  }
}

class RegexCleanupRule {
  const RegexCleanupRule({
    required this.pattern,
    required this.replacement,
    this.enabled = true,
  });

  final String pattern;
  final String replacement;
  final bool enabled;

  RegexCleanupRule copyWith({
    String? pattern,
    String? replacement,
    bool? enabled,
  }) =>
      RegexCleanupRule(
        pattern: pattern ?? this.pattern,
        replacement: replacement ?? this.replacement,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'pattern': pattern,
        'replacement': replacement,
        'enabled': enabled,
      };

  factory RegexCleanupRule.fromJson(Map<String, dynamic> json) =>
      RegexCleanupRule(
        pattern: json['pattern'] as String? ?? '',
        replacement: json['replacement'] as String? ?? '',
        enabled: json['enabled'] as bool? ?? true,
      );
}
