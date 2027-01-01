/// Canonical cross-engine reading position anchored via Readium Locator / EPUB CFI
/// or PDF page coordinates, plus UTC timestamp for serverless sync resolution.
class ReaderLocator {
  const ReaderLocator({
    required this.href,
    required this.mediaType,
    this.title,
    this.progression = 0.0,
    this.totalProgression = 0.0,
    this.position,
    this.cfi,
    this.highlightText,
    this.rawJson,
    required this.updatedAt,
  });

  final String href;
  final String mediaType;
  final String? title;
  final double progression;
  final double totalProgression;
  final int? position;
  final String? cfi;
  final String? highlightText;
  final Map<String, dynamic>? rawJson;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() {
    if (rawJson != null) {
      return {
        ...rawJson!,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
    }
    return {
      'href': href,
      'type': mediaType,
      if (title != null) 'title': title,
      'locations': {
        'progression': progression,
        'totalProgression': totalProgression,
        if (position != null) 'position': position,
        if (cfi != null) 'fragments': ['epubcfi($cfi)'],
      },
      if (highlightText != null) 'text': {'highlight': highlightText},
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ReaderLocator.fromJson(Map<String, dynamic> json) {
    final locations = (json['locations'] as Map<String, dynamic>?) ?? const {};
    final fragments =
        (locations['fragments'] as List<dynamic>?)?.cast<String>() ?? const [];
    final cfiFragment =
        fragments.where((f) => f.startsWith('epubcfi(')).firstOrNull;
    final textMap = json['text'] as Map<String, dynamic>?;

    return ReaderLocator(
      href: json['href'] as String? ?? '',
      mediaType: json['type'] as String? ?? 'application/xhtml+xml',
      title: json['title'] as String?,
      progression: (locations['progression'] as num?)?.toDouble() ?? 0.0,
      totalProgression: (locations['totalProgression'] as num?)?.toDouble() ?? 0.0,
      position: locations['position'] as int?,
      cfi: cfiFragment?.substring(8, cfiFragment.length - 1),
      highlightText: textMap?['highlight'] as String?,
      rawJson: Map<String, dynamic>.of(json),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}
