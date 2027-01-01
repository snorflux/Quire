import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../library/domain/library_repository.dart';
import '../../reader/domain/reader_repository.dart';
import '../domain/sync_config.dart';
import '../domain/sync_payload.dart';
import '../domain/sync_provider.dart';
import 'gdrive_sync_provider.dart';
import 'webdav_sync_provider.dart';

class SyncReport {
  const SyncReport({
    required this.syncedBooks,
    required this.updatedProgressCount,
    required this.updatedAnnotationsCount,
  });

  final int syncedBooks;
  final int updatedProgressCount;
  final int updatedAnnotationsCount;
}

class SyncEngine {
  SyncEngine(this._libraryRepo, this._readerRepo);

  final LibraryRepository _libraryRepo;
  final ReaderRepository _readerRepo;

  Future<File> get _configFile async {
    final base = await getApplicationSupportDirectory();
    return File(p.join(base.path, 'sync_config.json'));
  }

  Future<SyncConfig> loadConfig() async {
    final file = await _configFile;
    if (!await file.exists()) return const SyncConfig();
    try {
      return SyncConfig.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
    } catch (_) {
      return const SyncConfig();
    }
  }

  Future<void> saveConfig(SyncConfig config) async {
    final file = await _configFile;
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(config.toJson()), flush: true);
  }

  SyncProvider? buildProvider(SyncConfig config) {
    return switch (config.mode) {
      SyncBackendMode.none => null,
      SyncBackendMode.webdav when config.webdavUrl.trim().isNotEmpty =>
        WebDavSyncProvider(
          baseUri: Uri.parse(config.webdavUrl.trim()),
          username: config.webdavUsername.trim(),
          password: config.webdavPassword,
        ),
      SyncBackendMode.googleDrive
          when config.gdriveAccessToken.trim().isNotEmpty =>
        GDriveSyncProvider(accessToken: config.gdriveAccessToken.trim()),
      _ => null,
    };
  }

  Future<SyncReport> syncAll(SyncProvider provider) async {
    final books = await _libraryRepo.watchBooks().first;
    var updatedProgress = 0;
    var updatedAnnotations = 0;

    for (final book in books) {
      final localProgress = await _libraryRepo.getLastLocator(book.id);
      final localAnnotations =
          await _readerRepo.listAllAnnotationsIncludingDeleted(book.id);
      final localPayload = BookSyncPayload(
        bookId: book.id,
        updatedAt: DateTime.now().toUtc(),
        progress: localProgress,
        annotations: localAnnotations,
      );

      final remotePayload = await provider.pullBookState(book.id);
      if (remotePayload == null) {
        if (localProgress != null || localAnnotations.isNotEmpty) {
          await provider.pushBookState(localPayload);
        }
        continue;
      }

      final merged = BookSyncPayload.merge(localPayload, remotePayload);
      if (merged.progress != null &&
          (localProgress == null ||
              merged.progress!.updatedAt.isAfter(localProgress.updatedAt))) {
        await _libraryRepo.saveLocator(book.id, merged.progress!);
        updatedProgress++;
      }

      final localById = {for (final a in localAnnotations) a.id: a};
      for (final item in merged.annotations) {
        final cur = localById[item.id];
        if (cur == null || item.updatedAt.isAfter(cur.updatedAt)) {
          await _readerRepo.upsertSyncedAnnotation(item);
          updatedAnnotations++;
        }
      }

      await provider.pushBookState(merged);
    }

    return SyncReport(
      syncedBooks: books.length,
      updatedProgressCount: updatedProgress,
      updatedAnnotationsCount: updatedAnnotations,
    );
  }
}
