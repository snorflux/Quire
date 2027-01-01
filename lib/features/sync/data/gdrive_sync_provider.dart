import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/errors/app_exception.dart';
import '../domain/sync_payload.dart';
import '../domain/sync_provider.dart';

/// Optional Google Drive REST v3 (`appDataFolder`) serverless sync adapter
/// using a user-provided OAuth2 Bearer token (no mandatory backend/SDK).
class GDriveSyncProvider implements SyncProvider {
  GDriveSyncProvider({
    required this.accessToken,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String accessToken;
  final http.Client _http;

  @override
  String get providerId => 'google_drive';

  @override
  Future<bool> testConnection() async {
    if (accessToken.trim().isEmpty) return false;
    final res = await _http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/about?fields=user'),
      headers: _headers,
    );
    return res.statusCode < 400;
  }

  @override
  Future<BookSyncPayload?> pullBookState(String bookId) async {
    final fileId = await _findFileId(bookId);
    if (fileId == null) return null;
    final res = await _http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media'),
      headers: _headers,
    );
    if (res.statusCode >= 400) {
      throw SyncException('Drive pull failed (${res.statusCode})');
    }
    return BookSyncPayload.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> pushBookState(BookSyncPayload payload) async {
    final existingId = await _findFileId(payload.bookId);
    final jsonBody = jsonEncode(payload.toJson());
    if (existingId != null) {
      final res = await _http.patch(
        Uri.parse(
          'https://www.googleapis.com/upload/drive/v3/files/$existingId?uploadType=media',
        ),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonBody,
      );
      if (res.statusCode >= 400) {
        throw SyncException('Drive update failed (${res.statusCode})');
      }
      return;
    }

    const boundary = 'sun_reader_sync_boundary';
    final meta = jsonEncode({
      'name': 'sun_${payload.bookId}.json',
      'parents': ['appDataFolder'],
    });
    final multipartBody = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$meta\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n'
        '$jsonBody\r\n'
        '--$boundary--';

    final res = await _http.post(
      Uri.parse(
        'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart',
      ),
      headers: {
        ..._headers,
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: multipartBody,
    );
    if (res.statusCode >= 400) {
      throw SyncException('Drive create failed (${res.statusCode})');
    }
  }

  Future<String?> _findFileId(String bookId) async {
    final q = Uri.encodeQueryComponent("name='sun_$bookId.json' and trashed=false");
    final res = await _http.get(
      Uri.parse(
        'https://www.googleapis.com/drive/v3/files?spaces=appDataFolder&q=$q&fields=files(id)',
      ),
      headers: _headers,
    );
    if (res.statusCode >= 400) {
      throw SyncException('Drive query failed (${res.statusCode})');
    }
    final files = (jsonDecode(res.body) as Map<String, dynamic>)['files'] as List<dynamic>?;
    if (files == null || files.isEmpty) return null;
    return (files.first as Map<String, dynamic>)['id'] as String?;
  }

  Map<String, String> get _headers => {'Authorization': 'Bearer $accessToken'};
}
