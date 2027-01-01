enum BookFormat {
  epub,
  cbz,
  pdf;

  static BookFormat fromExtension(String ext) => switch (ext.toLowerCase()) {
        '.epub' => BookFormat.epub,
        '.cbz' => BookFormat.cbz,
        '.pdf' => BookFormat.pdf,
        _ => throw ArgumentError.value(ext, 'ext', 'Unsupported book format'),
      };
}

class Book {
  const Book({
    required this.id,
    required this.title,
    this.authors = '',
    this.series,
    this.seriesIndex,
    required this.format,
    required this.filePath,
    this.coverPath,
    this.typographyProfileId,
    this.progression = 0.0,
    required this.addedAt,
    this.lastOpenedAt,
  });

  final String id; // SHA-256 content hash
  final String title;
  final String authors;
  final String? series;
  final double? seriesIndex;
  final BookFormat format;
  final String filePath;
  final String? coverPath;
  final String? typographyProfileId;
  final double progression;
  final DateTime addedAt;
  final DateTime? lastOpenedAt;

  String? get displaySeries =>
      (series != null && series!.trim().isNotEmpty) ? series!.trim() : null;
}
