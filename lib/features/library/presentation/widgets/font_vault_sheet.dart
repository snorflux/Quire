import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../data/font_vault_service.dart';
import '../library_controller.dart';

class FontVaultSheet extends ConsumerStatefulWidget {
  const FontVaultSheet({super.key});

  @override
  ConsumerState<FontVaultSheet> createState() => _FontVaultSheetState();
}

class _FontVaultSheetState extends ConsumerState<FontVaultSheet> {
  final _customNameController = TextEditingController();
  String? _downloadingFamily;
  String? _error;

  @override
  void dispose() {
    _customNameController.dispose();
    super.dispose();
  }

  Future<void> _installGoogleFont(String family) async {
    setState(() {
      _downloadingFamily = family;
      _error = null;
    });
    try {
      await ref.read(customFontsProvider.notifier).installGoogleFont(family);
      if (mounted) _customNameController.clear();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _downloadingFamily = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final fontsAsync = ref.watch(customFontsProvider);
    final installedNames = (fontsAsync.value ?? const <CustomFontEntry>[])
        .map((e) => e.familyName.toLowerCase())
        .toSet();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.48,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return SunSheet(
          subtitle: 'Typeface Vault',
          title: 'Local & Google Fonts',
          trailing: SunPillButton(
            label: 'Local file',
            icon: Icons.add_rounded,
            style: SunPillStyle.secondary,
            compact: true,
            onTap: () => ref.read(customFontsProvider.notifier).importFonts(),
          ),
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
          child: Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Text(
                  'Installed typefaces',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.inkMuted,
                  ),
                ),
                const SizedBox(height: 10),
                fontsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Text('Failed to load fonts: $e'),
                  data: (fonts) {
                    if (fonts.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated.withValues(alpha: 0.6),
                          borderRadius:
                              BorderRadius.circular(palette.isEInk ? 2 : 14),
                        ),
                        child: Text(
                          'No custom fonts installed yet. Download a serif or sans family below or sideload a .ttf/.otf file.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: palette.inkMuted,
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final entry in fonts) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated
                                  .withValues(alpha: 0.55),
                              borderRadius:
                                  BorderRadius.circular(palette.isEInk ? 2 : 14),
                              border: palette.isEInk
                                  ? Border.all(color: palette.divider)
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.familyName,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: palette.accent,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Sphinx of black quartz, judge my vow.',
                                        style: TextStyle(
                                          fontFamily: entry.familyName,
                                          fontSize: 16,
                                          height: 1.3,
                                          color: palette.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove font',
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: palette.inkMuted,
                                  ),
                                  onPressed: () => ref
                                      .read(customFontsProvider.notifier)
                                      .deleteFont(entry),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                Container(height: 1, color: palette.divider),
                const SizedBox(height: 16),
                Text(
                  'Offline Google Fonts',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customNameController,
                        style: TextStyle(fontSize: 13.5, color: palette.ink),
                        decoration: SunReaderTheme.inputDecoration(
                          palette,
                          hintText: 'Search any Google Font (e.g. Alegreya)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SunPillButton(
                      label: 'Fetch',
                      compact: true,
                      onTap: _downloadingFamily != null
                          ? null
                          : () =>
                              _installGoogleFont(_customNameController.text),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(fontSize: 12.5, color: palette.accent),
                  ),
                ],
                const SizedBox(height: 14),
                for (final suggestion
                    in FontVaultService.curatedGoogleFonts) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                suggestion.family,
                                style: TextStyle(
                                  fontFamily: installedNames.contains(
                                          suggestion.family.toLowerCase())
                                      ? suggestion.family
                                      : 'serif',
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink,
                                ),
                              ),
                              Text(
                                suggestion.category,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (installedNames
                            .contains(suggestion.family.toLowerCase()))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Installed',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: palette.inkMuted,
                              ),
                            ),
                          )
                        else if (_downloadingFamily == suggestion.family)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: palette.accent,
                              ),
                            ),
                          )
                        else
                          SunPillButton(
                            label: 'Download',
                            style: SunPillStyle.outline,
                            compact: true,
                            onTap: _downloadingFamily != null
                                ? null
                                : () => _installGoogleFont(suggestion.family),
                          ),
                      ],
                    ),
                  ),
                  Container(height: 1, color: palette.divider),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
