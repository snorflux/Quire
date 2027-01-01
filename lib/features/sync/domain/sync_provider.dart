import 'sync_payload.dart';

/// Pluggable serverless sync contract (WebDAV, Google Drive appDataFolder, etc.).
abstract interface class SyncProvider {
  String get providerId;

  Future<bool> testConnection();
  Future<BookSyncPayload?> pullBookState(String bookId);
  Future<void> pushBookState(BookSyncPayload payload);
}
