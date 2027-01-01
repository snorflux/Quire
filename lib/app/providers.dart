import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/platform/folder_watcher_channel.dart';
import '../core/platform/hardware_keys_channel.dart';
import '../core/platform/reader_css_channel.dart';
import '../core/platform/share_intent_channel.dart';
import '../core/storage/app_database.dart';
import '../core/storage/file_vault.dart';
import '../features/library/data/book_importer.dart';
import '../features/library/data/book_metadata_extractor.dart';
import '../features/library/data/drift_library_repository.dart';
import '../features/library/data/font_vault_service.dart';
import '../features/library/domain/library_repository.dart';
import '../features/opds/data/opds_client.dart';
import '../features/opds/domain/opds_repository.dart';
import '../features/reader/data/drift_reader_repository.dart';
import '../features/reader/data/tts_audio_handler.dart';
import '../features/reader/domain/reader_preferences.dart';
import '../features/reader/domain/reader_repository.dart';
import '../features/sync/data/sync_engine.dart';
import '../features/sync/domain/sync_provider.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final fileVaultProvider = Provider<FileVault>((_) => FileVault());

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return DriftLibraryRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(fileVaultProvider),
  );
});

final readerRepositoryProvider = Provider<ReaderRepository>((ref) {
  return DriftReaderRepository(ref.watch(appDatabaseProvider));
});

final bookMetadataExtractorProvider = Provider<BookMetadataExtractor>(
  (_) => BookMetadataExtractor(),
);

final bookImporterProvider = Provider<BookImporter>((ref) {
  return BookImporter(
    ref.watch(fileVaultProvider),
    ref.watch(libraryRepositoryProvider),
    ref.watch(bookMetadataExtractorProvider),
    ref.watch(folderWatcherChannelProvider),
  );
});

final fontVaultServiceProvider = Provider<FontVaultService>((ref) {
  return FontVaultService(ref.watch(fileVaultProvider));
});

final opdsRepositoryProvider = Provider<OpdsRepository>((ref) {
  return OpdsClient(ref.watch(appDatabaseProvider));
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  return SyncEngine(
    ref.watch(libraryRepositoryProvider),
    ref.watch(readerRepositoryProvider),
  );
});

final hardwareKeysChannelProvider = Provider<HardwareKeysChannel>(
  (_) => HardwareKeysChannel(),
);

final folderWatcherChannelProvider = Provider<FolderWatcherChannel>(
  (_) => FolderWatcherChannel(),
);

final shareIntentChannelProvider = Provider<ShareIntentChannel>(
  (_) => ShareIntentChannel(),
);

final readerCssChannelProvider = Provider<ReaderCssChannel>(
  (_) => ReaderCssChannel(),
);

final ttsAudioHandlerProvider = Provider<SunTtsAudioHandler>(
  (_) => SunTtsAudioHandler(),
);

/// Active serverless sync provider (null until configured by user).
final syncProvider = Provider<SyncProvider?>((_) => null);

class ReaderPreferencesNotifier extends Notifier<ReaderPreferences> {
  @override
  ReaderPreferences build() {
    _hydrate();
    return const ReaderPreferences();
  }

  Future<void> _hydrate() async {
    final loaded = await ref.read(readerRepositoryProvider).loadPreferences();
    state = loaded;
  }

  Future<void> update(ReaderPreferences next) async {
    state = next;
    await ref.read(readerRepositoryProvider).savePreferences(next);
  }

  Future<void> toggleEInk() =>
      update(state.copyWith(eInkMode: !state.eInkMode));
}

final readerPreferencesProvider =
    NotifierProvider<ReaderPreferencesNotifier, ReaderPreferences>(
  ReaderPreferencesNotifier.new,
);
