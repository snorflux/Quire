import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/errors/app_exception.dart';
import '../../../core/platform/local_network_channel.dart';
import '../domain/sync_payload.dart';
import '../domain/sync_provider.dart';

/// Lightweight WebDAV JSON sync adapter for progress, highlights, and bookmarks.
class WebDavSyncProvider implements SyncProvider {
  WebDavSyncProvider({
    required this.baseUri,
    required this.username,
    required this.password,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final Uri baseUri;
  final String username;
  final String password;
  final http.Client _http;
  bool _dirsEnsured = false;

  @override
  String get providerId => 'webdav';

  @override
  Future<bool> testConnection() async {
    try {
      if (!await LocalNetworkChannel.ensureAccessForUri(baseUri)) {
        return false;
      }
      final req = http.Request('PROPFIND', baseUri)
        ..headers.addAll({..._authHeaders(), 'Depth': '0'});
      final streamed =
          await _http.send(req).timeout(const Duration(seconds: 10));
      return streamed.statusCode < 400 || streamed.statusCode == 207;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<BookSyncPayload?> pullBookState(String bookId) async {
    if (!await LocalNetworkChannel.ensureAccessForUri(baseUri)) {
      throw SyncException(
        'Local network permission is required to sync with ${baseUri.host}.',
      );
    }
    final target = _stateUri(bookId);
    final res = await _http
        .get(target, headers: _authHeaders())
        .timeout(const Duration(seconds: 15));
    if (res.statusCode == 404) return null;
    if (res.statusCode >= 400) {
      throw SyncException('WebDAV pull failed (${res.statusCode})');
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return BookSyncPayload.fromJson(json);
  }

  @override
  Future<void> pushBookState(BookSyncPayload payload) async {
    if (!await LocalNetworkChannel.ensureAccessForUri(baseUri)) {
      throw SyncException(
        'Local network permission is required to sync with ${baseUri.host}.',
      );
    }
    await _ensureDirectories();
    final res = await _http
        .put(
          _stateUri(payload.bookId),
          headers: {..._authHeaders(), 'Content-Type': 'application/json'},
          body: jsonEncode(payload.toJson()),
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode >= 400) {
      throw SyncException('WebDAV push failed (${res.statusCode})');
    }
  }

  Future<void> _ensureDirectories() async {
    if (_dirsEnsured) return;
    for (final segment in const ['sun_reader/', 'sun_reader/state/']) {
      final req = http.Request('MKCOL', _normalizedBase.resolve(segment))
        ..headers.addAll(_authHeaders());
      final res = await _http.send(req).timeout(const Duration(seconds: 10));
      // 201 Created, 405 Method Not Allowed (already exists), 301/409 tolerable.
      if (res.statusCode >= 500) {
        throw SyncException('WebDAV MKCOL failed (${res.statusCode})');
      }
    }
    _dirsEnsured = true;
  }

  Uri get _normalizedBase {
    final str = baseUri.toString();
    return Uri.parse(str.endsWith('/') ? str : '$str/');
  }

  Uri _stateUri(String bookId) =>
      _normalizedBase.resolve('sun_reader/state/$bookId.json');

  Map<String, String> _authHeaders() {
    if (username.isEmpty && password.isEmpty) return const {};
    final token = base64Encode(utf8.encode('$username:$password'));
    return {'Authorization': 'Basic $token'};
  }
}
