class OpdsCatalog {
  const OpdsCatalog({
    required this.id,
    required this.name,
    required this.baseUrl,
    this.username,
    this.password,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String? username;
  final String? password;
}

class OpdsAcquisitionLink {
  const OpdsAcquisitionLink({
    required this.href,
    required this.mediaType,
    this.rel = 'http://opds-spec.org/acquisition',
  });

  final String href;
  final String mediaType;
  final String rel;

  String get shortFormatLabel {
    final mt = mediaType.toLowerCase();
    if (mt.contains('epub')) return 'EPUB';
    if (mt.contains('pdf')) return 'PDF';
    if (mt.contains('cbz') || mt.contains('comicbook')) return 'CBZ';
    return 'BOOK';
  }
}

class OpdsEntry {
  const OpdsEntry({
    required this.id,
    required this.title,
    this.authors = const [],
    this.summary,
    this.coverHref,
    this.links = const [],
    this.navigationHref,
  });

  final String id;
  final String title;
  final List<String> authors;
  final String? summary;
  final String? coverHref;
  final List<OpdsAcquisitionLink> links;
  final String? navigationHref;

  bool get isCatalogFolder => navigationHref != null && links.isEmpty;
}

class OpdsFeed {
  const OpdsFeed({
    required this.title,
    required this.entries,
    this.nextPageHref,
    this.searchTemplateHref,
  });

  final String title;
  final List<OpdsEntry> entries;
  final String? nextPageHref;
  final String? searchTemplateHref;
}
