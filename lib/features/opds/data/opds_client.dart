import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:xml/xml.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/storage/app_database.dart' as db;
import '../domain/opds_entry.dart';
import '../domain/opds_repository.dart';

/// OPDS 1.2 (Atom/XML) & OPDS 2.0 (JSON) client for Calibre Content Server and catalogs.
class OpdsClient implements OpdsRepository {
  OpdsClient(this._database, {http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final db.AppDatabase _database;
  final http.Client _http;

  Future<File> get _secretsFile async {
    final base = await getApplicationSupportDirectory();
    return File(p.join(base.path, 'opds_secrets.json'));
  }

  Future<Map<String, String>> _loadSecrets() async {
    final file = await _secretsFile;
    if (!await file.exists()) return const {};
    try {
      final raw = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return raw.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return const {};
    }
  }

  Future<void> _saveSecret(String catalogId, String? password) async {
    final file = await _secretsFile;
    final current = Map<String, String>.from(await _loadSecrets());
    if (password == null || password.isEmpty) {
      current.remove(catalogId);
    } else {
      current[catalogId] = password;
    }
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(current), flush: true);
  }

  @override
  Stream<List<OpdsCatalog>> watchCatalogs() {
    return _database.select(_database.opdsCatalogs).watch().asyncMap((rows) async {
      final secrets = await _loadSecrets();
      return rows
          .map(
            (r) => OpdsCatalog(
              id: r.id,
              name: r.name,
              baseUrl: r.baseUrl,
              username: r.username,
              password: secrets[r.id],
            ),
          )
          .toList(growable: false);
    });
  }

  @override
  Future<void> saveCatalog(OpdsCatalog catalog) async {
    await _database.into(_database.opdsCatalogs).insertOnConflictUpdate(
          db.OpdsCatalogsCompanion.insert(
            id: catalog.id,
            name: catalog.name,
            baseUrl: catalog.baseUrl,
            username: Value(catalog.username),
          ),
        );
    await _saveSecret(catalog.id, catalog.password);
  }

  @override
  Future<void> deleteCatalog(String id) async {
    await (_database.delete(_database.opdsCatalogs)..where((t) => t.id.equals(id)))
        .go();
    await _saveSecret(id, null);
  }

  @override
  Future<OpdsFeed> fetchFeed(Uri url, {String? username, String? password}) async {
    final response = await _http
        .get(url, headers: _authHeaders(username, password))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) {
      throw OpdsException('OPDS HTTP ${response.statusCode} for $url');
    }

    final body = utf8.decode(response.bodyBytes, allowMalformed: true).trimLeft();
    if (body.startsWith('{')) {
      return parseOpds2Json(url, body);
    }
    return parseAtomXml(url, body);
  }

  @override
  Future<OpdsFeed> searchFeed(
    String searchTemplateHref,
    String query, {
    String? username,
    String? password,
  }) async {
    final encoded = Uri.encodeQueryComponent(query.trim());
    var resolvedUrl = searchTemplateHref;
    if (resolvedUrl.contains('{searchTerms}') ||
        resolvedUrl.contains('%7BsearchTerms%7D')) {
      resolvedUrl = resolvedUrl
          .replaceAll('{searchTerms}', encoded)
          .replaceAll('%7BsearchTerms%7D', encoded);
    } else {
      resolvedUrl =
          '$resolvedUrl${resolvedUrl.contains('?') ? '&' : '?'}query=$encoded';
    }
    return fetchFeed(
      Uri.parse(resolvedUrl),
      username: username,
      password: password,
    );
  }

  /// Pure Atom/XML parser (OPDS 1.2) exposed for unit testing.
  static OpdsFeed parseAtomXml(Uri baseUrl, String xmlBody) {
    final doc = XmlDocument.parse(xmlBody);
    final feed = doc.rootElement;
    final title = feed.getElement('title')?.innerText.trim() ?? 'OPDS Catalog';

    String? nextHref;
    String? searchHref;
    for (final link in feed.findElements('link')) {
      final rel = link.getAttribute('rel') ?? '';
      final href = link.getAttribute('href');
      final type = link.getAttribute('type') ?? '';
      if (href == null || href.isEmpty) continue;
      if (rel == 'next') {
        nextHref = baseUrl.resolve(href).toString();
      } else if (rel == 'search' &&
          (type.contains('atom+xml') || !type.contains('opensearchdescription'))) {
        searchHref = baseUrl
            .resolve(href)
            .toString()
            .replaceAll('%7BsearchTerms%7D', '{searchTerms}');
      }
    }

    final entries = feed.findElements('entry').map((el) {
      final links = el.findElements('link').toList(growable: false);
      final acquisitionLinks = links
          .where((l) => (l.getAttribute('rel') ?? '').contains('acquisition'))
          .where((l) => _isSupportedBookMime(l.getAttribute('type') ?? ''))
          .map(
            (l) => OpdsAcquisitionLink(
              href: baseUrl.resolve(l.getAttribute('href') ?? '').toString(),
              mediaType: l.getAttribute('type') ?? 'application/epub+zip',
              rel: l.getAttribute('rel') ?? '',
            ),
          )
          .toList(growable: false);

      final coverHref = links
          .where((l) {
            final rel = l.getAttribute('rel') ?? '';
            return rel.contains('opds-spec.org/image');
          })
          .map((l) => l.getAttribute('href'))
          .whereType<String>()
          .map((h) => baseUrl.resolve(h).toString())
          .firstOrNull;

      final navHref = links
          .where((l) =>
              (l.getAttribute('type') ?? '').contains('atom+xml') &&
              !(l.getAttribute('rel') ?? '').contains('acquisition'))
          .map((l) => l.getAttribute('href'))
          .whereType<String>()
          .map((h) => baseUrl.resolve(h).toString())
          .firstOrNull;

      return OpdsEntry(
        id: el.getElement('id')?.innerText.trim() ?? '',
        title: el.getElement('title')?.innerText.trim() ?? 'Untitled',
        authors: el
            .findElements('author')
            .map((a) => a.getElement('name')?.innerText.trim() ?? '')
            .where((n) => n.isNotEmpty)
            .toList(growable: false),
        summary: el.getElement('summary')?.innerText.trim() ??
            el.getElement('content')?.innerText.trim(),
        coverHref: coverHref,
        links: acquisitionLinks,
        navigationHref: navHref,
      );
    }).toList(growable: false);

    return OpdsFeed(
      title: title,
      entries: entries,
      nextPageHref: nextHref,
      searchTemplateHref: searchHref,
    );
  }

  /// Pure OPDS 2.0 JSON parser exposed for unit testing.
  static OpdsFeed parseOpds2Json(Uri baseUrl, String jsonBody) {
    final root = jsonDecode(jsonBody) as Map<String, dynamic>;
    final metadata = (root['metadata'] as Map<String, dynamic>?) ?? const {};
    final title = metadata['title'] as String? ?? 'OPDS 2.0 Catalog';

    final feedLinks = (root['links'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>() ??
        const [];
    String? nextHref;
    String? searchHref;
    for (final l in feedLinks) {
      final rel = l['rel']?.toString() ?? '';
      final href = l['href']?.toString();
      if (href == null) continue;
      if (rel == 'next') nextHref = baseUrl.resolve(href).toString();
      if (rel == 'search') searchHref = baseUrl.resolve(href).toString();
    }

    final entries = <OpdsEntry>[];
    for (final nav in (root['navigation'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>() ??
        const <Map<String, dynamic>>[]) {
      final href = nav['href']?.toString();
      if (href == null) continue;
      entries.add(
        OpdsEntry(
          id: href,
          title: nav['title']?.toString() ?? 'Section',
          navigationHref: baseUrl.resolve(href).toString(),
        ),
      );
    }

    for (final pub in (root['publications'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>() ??
        const <Map<String, dynamic>>[]) {
      final pubMeta = (pub['metadata'] as Map<String, dynamic>?) ?? const {};
      final pubLinks = (pub['links'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .toList() ??
          const [];
      final images = (pub['images'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .toList() ??
          const [];

      final acq = pubLinks
          .where((l) => (l['rel']?.toString() ?? '').contains('acquisition'))
          .where((l) => _isSupportedBookMime(l['type']?.toString() ?? ''))
          .map(
            (l) => OpdsAcquisitionLink(
              href: baseUrl.resolve(l['href']?.toString() ?? '').toString(),
              mediaType: l['type']?.toString() ?? 'application/epub+zip',
              rel: l['rel']?.toString() ?? '',
            ),
          )
          .toList(growable: false);

      final coverHref = images.isNotEmpty && images.first['href'] != null
          ? baseUrl.resolve(images.first['href'].toString()).toString()
          : null;

      entries.add(
        OpdsEntry(
          id: pubMeta['identifier']?.toString() ??
              pubMeta['title']?.toString() ??
              '',
          title: pubMeta['title']?.toString() ?? 'Untitled',
          authors: _extractOpds2Authors(pubMeta['author']),
          summary: pubMeta['description']?.toString(),
          coverHref: coverHref,
          links: acq,
        ),
      );
    }

    return OpdsFeed(
      title: title,
      entries: entries,
      nextPageHref: nextHref,
      searchTemplateHref: searchHref,
    );
  }

  static List<String> _extractOpds2Authors(dynamic raw) {
    if (raw is String) return [raw];
    if (raw is Map<String, dynamic>) {
      final name = raw['name']?.toString();
      return name == null ? const [] : [name];
    }
    if (raw is List) {
      return raw
          .map((item) => item is Map ? item['name']?.toString() : item?.toString())
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .toList(growable: false);
    }
    return const [];
  }

  static bool _isSupportedBookMime(String mime) {
    final lower = mime.toLowerCase();
    return lower.contains('epub') ||
        lower.contains('pdf') ||
        lower.contains('cbz') ||
        lower.contains('comicbook');
  }

  @override
  Future<File> downloadPublication(
    OpdsAcquisitionLink link, {
    required Directory destinationDir,
    String? username,
    String? password,
  }) async {
    final uri = Uri.parse(link.href);
    final response = await _http
        .get(uri, headers: _authHeaders(username, password))
        .timeout(const Duration(minutes: 2));
    if (response.statusCode >= 400) {
      throw OpdsException('Download failed (${response.statusCode}) for $uri');
    }
    final ext = switch (link.shortFormatLabel) {
      'PDF' => '.pdf',
      'CBZ' => '.cbz',
      _ => '.epub',
    };
    var filename = p.basename(uri.path);
    if (filename.isEmpty || !filename.contains('.')) {
      filename = 'opds_${DateTime.now().millisecondsSinceEpoch}$ext';
    }
    final target = File(p.join(destinationDir.path, filename));
    return target.writeAsBytes(response.bodyBytes, flush: true);
  }

  Map<String, String> _authHeaders(String? username, String? password) {
    if (username == null || username.isEmpty || password == null) return const {};
    final token = base64Encode(utf8.encode('$username:$password'));
    return {'Authorization': 'Basic $token'};
  }
}
