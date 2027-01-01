import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/sun_reader_theme.dart';
import '../domain/sync_config.dart';
import 'sync_controller.dart';

class SyncSettingsScreen extends ConsumerStatefulWidget {
  const SyncSettingsScreen({super.key});

  @override
  ConsumerState<SyncSettingsScreen> createState() => _SyncSettingsScreenState();
}

class _SyncSettingsScreenState extends ConsumerState<SyncSettingsScreen> {
  final _webdavUrlCtrl = TextEditingController();
  final _webdavUserCtrl = TextEditingController();
  final _webdavPassCtrl = TextEditingController();
  final _driveTokenCtrl = TextEditingController();
  bool _seeded = false;

  @override
  void dispose() {
    _webdavUrlCtrl.dispose();
    _webdavUserCtrl.dispose();
    _webdavPassCtrl.dispose();
    _driveTokenCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final ui = ref.watch(syncControllerProvider);
    final controller = ref.read(syncControllerProvider.notifier);

    if (!_seeded &&
        (ui.config.webdavUrl.isNotEmpty ||
            ui.config.gdriveAccessToken.isNotEmpty)) {
      _webdavUrlCtrl.text = ui.config.webdavUrl;
      _webdavUserCtrl.text = ui.config.webdavUsername;
      _webdavPassCtrl.text = ui.config.webdavPassword;
      _driveTokenCtrl.text = ui.config.gdriveAccessToken;
      _seeded = true;
    }

    return SunScaffold(
      subtitle: 'Serverless Sync',
      title: 'Sync & Watched Folder',
      loading: ui.busy,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          if (ui.statusMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 14),
                border: palette.isEInk
                    ? Border.all(color: palette.divider)
                    : null,
              ),
              child: Text(
                ui.statusMessage!,
                style: TextStyle(fontSize: 13, color: palette.ink),
              ),
            ),
            const SizedBox(height: 18),
          ],
          Text(
            'Sync backend (JSON state only)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.accent,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: palette.surfaceElevated,
              borderRadius: BorderRadius.circular(palette.isEInk ? 4 : 999),
            ),
            child: Row(
              children: [
                for (final mode in SyncBackendMode.values)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => controller.saveConfig(
                        ui.config.copyWith(mode: mode),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ui.config.mode == mode
                              ? palette.surfacePaperWhite
                              : Colors.transparent,
                          borderRadius:
                              BorderRadius.circular(palette.isEInk ? 2 : 999),
                          border: (ui.config.mode == mode && palette.isEInk)
                              ? Border.all(color: palette.ink)
                              : null,
                        ),
                        child: Text(
                          switch (mode) {
                            SyncBackendMode.none => 'Off',
                            SyncBackendMode.webdav => 'WebDAV',
                            SyncBackendMode.googleDrive => 'Google Drive',
                          },
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: ui.config.mode == mode
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: ui.config.mode == mode
                                ? palette.ink
                                : palette.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (ui.config.mode == SyncBackendMode.webdav) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _webdavUrlCtrl,
              style: TextStyle(color: palette.ink),
              decoration: SunReaderTheme.inputDecoration(
                palette,
                labelText: 'WebDAV Base URL (Nextcloud / rclone / Synology)',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _webdavUserCtrl,
                    style: TextStyle(color: palette.ink),
                    decoration: SunReaderTheme.inputDecoration(
                      palette,
                      labelText: 'Username',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _webdavPassCtrl,
                    obscureText: true,
                    style: TextStyle(color: palette.ink),
                    decoration: SunReaderTheme.inputDecoration(
                      palette,
                      labelText: 'Password',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SunPillButton(
              label: 'Save WebDAV credentials',
              style: SunPillStyle.secondary,
              expand: true,
              onTap: () => controller.saveConfig(
                ui.config.copyWith(
                  webdavUrl: _webdavUrlCtrl.text.trim(),
                  webdavUsername: _webdavUserCtrl.text.trim(),
                  webdavPassword: _webdavPassCtrl.text,
                ),
              ),
            ),
          ],
          if (ui.config.mode == SyncBackendMode.googleDrive) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _driveTokenCtrl,
              style: TextStyle(color: palette.ink),
              decoration: SunReaderTheme.inputDecoration(
                palette,
                labelText: 'OAuth2 Bearer Token (drive.appdata scope)',
              ),
            ),
            const SizedBox(height: 12),
            SunPillButton(
              label: 'Save token',
              style: SunPillStyle.secondary,
              expand: true,
              onTap: () => controller.saveConfig(
                ui.config.copyWith(
                  gdriveAccessToken: _driveTokenCtrl.text.trim(),
                ),
              ),
            ),
          ],
          if (ui.config.mode != SyncBackendMode.none) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SunPillButton(
                    label: 'Test',
                    style: SunPillStyle.outline,
                    expand: true,
                    onTap: ui.busy ? null : controller.testConnection,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SunPillButton(
                    label: 'Sync now',
                    style: SunPillStyle.accent,
                    expand: true,
                    onTap: ui.busy ? null : controller.syncNow,
                  ),
                ),
              ],
            ),
            if (ui.config.lastSyncedAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'Last synced: ${ui.config.lastSyncedAt!.toLocal()}',
                style: TextStyle(fontSize: 12, color: palette.inkMuted),
              ),
            ],
          ],
          const SizedBox(height: 26),
          Container(height: 1, color: palette.divider),
          const SizedBox(height: 20),
          Text(
            'Local watched folder',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.accent,
            ),
          ),
          const SizedBox(height: 8),
          if (!ui.folderWatcherSupported)
            Text(
              'Watched folder scanning is Android-only. iOS enforces app sandboxing—import via Files or the Share Sheet instead.',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: palette.inkMuted,
              ),
            )
          else ...[
            Text(
              ui.config.watchedFolderUri ??
                  'No watched folder configured. Pick a directory to auto-import new EPUB, CBZ, and PDF files on launch.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: palette.inkMuted,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SunPillButton(
                  label: 'Select folder',
                  style: SunPillStyle.outline,
                  onTap: ui.busy ? null : controller.selectWatchedFolder,
                ),
                if (ui.config.watchedFolderUri != null) ...[
                  SunPillButton(
                    label: 'Scan now',
                    style: SunPillStyle.primary,
                    onTap: ui.busy ? null : controller.scanWatchedFolder,
                  ),
                  SunPillButton(
                    label: 'Clear',
                    style: SunPillStyle.secondary,
                    onTap: ui.busy ? null : controller.clearWatchedFolder,
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
