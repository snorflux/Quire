enum SyncBackendMode { none, webdav, googleDrive }

class SyncConfig {
  const SyncConfig({
    this.mode = SyncBackendMode.none,
    this.webdavUrl = '',
    this.webdavUsername = '',
    this.webdavPassword = '',
    this.gdriveAccessToken = '',
    this.watchedFolderUri,
    this.lastSyncedAt,
  });

  final SyncBackendMode mode;
  final String webdavUrl;
  final String webdavUsername;
  final String webdavPassword;
  final String gdriveAccessToken;
  final String? watchedFolderUri;
  final DateTime? lastSyncedAt;

  SyncConfig copyWith({
    SyncBackendMode? mode,
    String? webdavUrl,
    String? webdavUsername,
    String? webdavPassword,
    String? gdriveAccessToken,
    String? watchedFolderUri,
    bool clearWatchedFolder = false,
    DateTime? lastSyncedAt,
  }) {
    return SyncConfig(
      mode: mode ?? this.mode,
      webdavUrl: webdavUrl ?? this.webdavUrl,
      webdavUsername: webdavUsername ?? this.webdavUsername,
      webdavPassword: webdavPassword ?? this.webdavPassword,
      gdriveAccessToken: gdriveAccessToken ?? this.gdriveAccessToken,
      watchedFolderUri: clearWatchedFolder
          ? null
          : (watchedFolderUri ?? this.watchedFolderUri),
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'webdavUrl': webdavUrl,
        'webdavUsername': webdavUsername,
        'webdavPassword': webdavPassword,
        'gdriveAccessToken': gdriveAccessToken,
        if (watchedFolderUri != null) 'watchedFolderUri': watchedFolderUri,
        if (lastSyncedAt != null)
          'lastSyncedAt': lastSyncedAt!.toUtc().toIso8601String(),
      };

  factory SyncConfig.fromJson(Map<String, dynamic> json) => SyncConfig(
        mode: SyncBackendMode.values.byName(
          json['mode'] as String? ?? SyncBackendMode.none.name,
        ),
        webdavUrl: json['webdavUrl'] as String? ?? '',
        webdavUsername: json['webdavUsername'] as String? ?? '',
        webdavPassword: json['webdavPassword'] as String? ?? '',
        gdriveAccessToken: json['gdriveAccessToken'] as String? ?? '',
        watchedFolderUri: json['watchedFolderUri'] as String?,
        lastSyncedAt:
            DateTime.tryParse(json['lastSyncedAt'] as String? ?? '')?.toUtc(),
      );
}
