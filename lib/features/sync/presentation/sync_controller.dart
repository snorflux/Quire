import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/sync_config.dart';

class SyncUiState {
  const SyncUiState({
    this.config = const SyncConfig(),
    this.folderWatcherSupported = false,
    this.busy = false,
    this.statusMessage,
  });

  final SyncConfig config;
  final bool folderWatcherSupported;
  final bool busy;
  final String? statusMessage;

  SyncUiState copyWith({
    SyncConfig? config,
    bool? folderWatcherSupported,
    bool? busy,
    String? statusMessage,
    bool clearStatus = false,
  }) {
    return SyncUiState(
      config: config ?? this.config,
      folderWatcherSupported:
          folderWatcherSupported ?? this.folderWatcherSupported,
      busy: busy ?? this.busy,
      statusMessage:
          clearStatus ? null : (statusMessage ?? this.statusMessage),
    );
  }
}

class SyncController extends Notifier<SyncUiState> {
  @override
  SyncUiState build() {
    unawaited(_hydrate());
    return const SyncUiState();
  }

  Future<void> _hydrate() async {
    final config = await ref.read(syncEngineProvider).loadConfig();
    final watcherSupported =
        await ref.read(folderWatcherChannelProvider).isSupported();
    state = state.copyWith(
      config: config,
      folderWatcherSupported: watcherSupported,
    );
  }

  Future<void> saveConfig(SyncConfig next) async {
    state = state.copyWith(config: next, clearStatus: true);
    await ref.read(syncEngineProvider).saveConfig(next);
  }

  Future<void> testConnection() async {
    final engine = ref.read(syncEngineProvider);
    final provider = engine.buildProvider(state.config);
    if (provider == null) {
      state = state.copyWith(statusMessage: 'Configure a sync backend first.');
      return;
    }
    state = state.copyWith(busy: true, clearStatus: true);
    try {
      final ok = await provider.testConnection();
      state = state.copyWith(
        statusMessage: ok
            ? 'Connection verified (${provider.providerId}).'
            : 'Connection failed. Check URL and credentials.',
      );
    } catch (e) {
      state = state.copyWith(statusMessage: 'Error: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> syncNow() async {
    final engine = ref.read(syncEngineProvider);
    final provider = engine.buildProvider(state.config);
    if (provider == null) {
      state = state.copyWith(statusMessage: 'No active sync backend.');
      return;
    }
    state = state.copyWith(busy: true, clearStatus: true);
    try {
      final report = await engine.syncAll(provider);
      final updated = state.config.copyWith(lastSyncedAt: DateTime.now().toUtc());
      await engine.saveConfig(updated);
      state = state.copyWith(
        config: updated,
        statusMessage:
            'Synced ${report.syncedBooks} volumes (${report.updatedProgressCount} progress, ${report.updatedAnnotationsCount} annotations updated).',
      );
    } catch (e) {
      state = state.copyWith(statusMessage: 'Sync failed: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> selectWatchedFolder() async {
    final uri =
        await ref.read(folderWatcherChannelProvider).selectWatchedFolder();
    if (uri == null || uri.isEmpty) return;
    await saveConfig(state.config.copyWith(watchedFolderUri: uri));
    await scanWatchedFolder();
  }

  Future<void> scanWatchedFolder() async {
    final uri = state.config.watchedFolderUri;
    if (uri == null || uri.isEmpty) return;
    state = state.copyWith(busy: true, clearStatus: true);
    try {
      final paths =
          await ref.read(folderWatcherChannelProvider).scanWatchedFolder(uri);
      final imported = await ref.read(bookImporterProvider).importPaths(paths);
      state = state.copyWith(
        statusMessage: 'Scanned folder: ${imported.length} volumes indexed.',
      );
    } catch (e) {
      state = state.copyWith(statusMessage: 'Folder scan failed: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> clearWatchedFolder() async {
    final uri = state.config.watchedFolderUri;
    if (uri != null) {
      await ref.read(folderWatcherChannelProvider).releaseWatchedFolder(uri);
    }
    await saveConfig(state.config.copyWith(clearWatchedFolder: true));
    state = state.copyWith(statusMessage: 'Watched folder cleared.');
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncUiState>(
  SyncController.new,
);
