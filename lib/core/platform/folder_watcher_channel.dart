import 'dart:async';

import 'package:flutter/services.dart';

/// Platform-channel bridge for folder batch import and persisted SAF folder watching.
class FolderWatcherChannel {
  FolderWatcherChannel({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _method = methodChannel ?? const MethodChannel('dev.sunreader/folder_watcher'),
        _events = eventChannel ?? const EventChannel('dev.sunreader/folder_watcher_events');

  final MethodChannel _method;
  final EventChannel _events;

  Future<bool> isSupported() async {
    try {
      return (await _method.invokeMethod<bool>('isSupported')) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens native SAF folder picker on Android and returns cached readable file paths.
  /// Returns `null` on platforms where native folder tree extraction is unsupported.
  Future<List<String>?> pickFolderBooks() async {
    try {
      final result = await _method.invokeListMethod<String>('pickFolderBooks');
      return result ?? const [];
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED') return null;
      rethrow;
    }
  }

  /// Prompts the user to pick a persistent SAF folder on Android and returns its URI.
  Future<String?> selectWatchedFolder() async {
    try {
      return await _method.invokeMethod<String>('selectWatchedFolder');
    } on MissingPluginException {
      return null;
    }
  }

  /// Scans a previously persisted SAF tree URI for EPUB/CBZ/PDF files.
  Future<List<String>> scanWatchedFolder(String directoryUri) async {
    try {
      final res = await _method.invokeListMethod<String>(
        'scanWatchedFolder',
        {'uri': directoryUri},
      );
      return res ?? const [];
    } on MissingPluginException {
      return const [];
    }
  }

  Future<void> releaseWatchedFolder(String directoryUri) async {
    try {
      await _method.invokeMethod<void>(
        'releaseWatchedFolder',
        {'uri': directoryUri},
      );
    } on MissingPluginException {
      // No-op on unsupported platforms.
    }
  }

  Stream<String> get discoveredFileUris =>
      _events.receiveBroadcastStream().where((e) => e is String).cast<String>();
}
