import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/providers.dart';
import '../../../core/theme/sun_reader_theme.dart';
import '../data/opds_client.dart';
import '../domain/opds_entry.dart';

final opdsCatalogsProvider = StreamProvider<List<OpdsCatalog>>((ref) {
  return ref.watch(opdsRepositoryProvider).watchCatalogs();
});

class OpdsScreen extends ConsumerStatefulWidget {
  const OpdsScreen({super.key});

  @override
  ConsumerState<OpdsScreen> createState() => _OpdsScreenState();
}

class _OpdsScreenState extends ConsumerState<OpdsScreen> {
  OpdsCatalog? _activeCatalog;
  final List<OpdsFeed> _history = [];
  bool _loading = false;
  String? _error;
  String? _downloadingEntryId;
  final Set<String> _downloadedIds = {};
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCatalog(OpdsCatalog catalog) async {
    setState(() {
      _activeCatalog = catalog;
      _history.clear();
      _error = null;
    });
    try {
      await _loadUrl(
        OpdsClient.normalizeFeedUri(catalog.baseUrl),
        replaceHistory: true,
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _loadUrl(Uri url, {bool replaceHistory = false}) async {
    final catalog = _activeCatalog;
    if (catalog == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final feed = await ref.read(opdsRepositoryProvider).fetchFeed(
            url,
            username: catalog.username,
            password: catalog.password,
          );
      if (!mounted) return;
      setState(() {
        if (replaceHistory) _history.clear();
        _history.add(feed);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _runSearch(String query) async {
    final catalog = _activeCatalog;
    final template = _history.lastOrNull?.searchTemplateHref;
    if (catalog == null || template == null || query.trim().isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final feed = await ref.read(opdsRepositoryProvider).searchFeed(
            template,
            query,
            username: catalog.username,
            password: catalog.password,
          );
      if (mounted) setState(() => _history.add(feed));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadEntry(OpdsEntry entry, OpdsAcquisitionLink link) async {
    final catalog = _activeCatalog;
    if (catalog == null) return;
    setState(() {
      _downloadingEntryId = entry.id;
      _error = null;
    });
    File? tempFile;
    try {
      final tmpDir = await getTemporaryDirectory();
      tempFile = await ref.read(opdsRepositoryProvider).downloadPublication(
            link,
            destinationDir: tmpDir,
            username: catalog.username,
            password: catalog.password,
          );
      await ref.read(bookImporterProvider).importFile(tempFile);
      if (mounted) {
        setState(() => _downloadedIds.add(entry.id));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (tempFile != null && await tempFile.exists()) {
        await tempFile.delete();
      }
      if (mounted) setState(() => _downloadingEntryId = null);
    }
  }

  void _handleBack() {
    if (_history.length > 1) {
      setState(() => _history.removeLast());
    } else if (_activeCatalog != null) {
      setState(() {
        _activeCatalog = null;
        _history.clear();
        _error = null;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final currentFeed = _history.lastOrNull;
    final title = _activeCatalog == null
        ? 'OPDS & Calibre'
        : (currentFeed?.title ?? _activeCatalog!.name);
    final subtitle = _activeCatalog == null
        ? 'Network catalogs'
        : _activeCatalog!.name;

    return PopScope(
      canPop: _activeCatalog == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: SunScaffold(
        title: title,
        subtitle: subtitle,
        onBack: _handleBack,
        loading: _loading,
        actions: [
          if (_activeCatalog == null)
            SunPillButton(
              label: 'Add feed',
              icon: Icons.add_rounded,
              style: SunPillStyle.secondary,
              compact: true,
              onTap: () => _showAddCatalogSheet(context),
            ),
        ],
        banner: _error == null
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius:
                        BorderRadius.circular(palette.isEInk ? 2 : 12),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(fontSize: 12.5, color: palette.accent),
                  ),
                ),
              ),
        body: _activeCatalog == null
            ? _buildCatalogList(palette)
            : _buildFeedBody(palette, currentFeed),
      ),
    );
  }

  Widget _buildCatalogList(SunPalette palette) {
    final catalogsAsync = ref.watch(opdsCatalogsProvider);
    return catalogsAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: palette.accent),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (catalogs) {
        if (catalogs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 2,
                  decoration: BoxDecoration(
                    color: palette.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No OPDS feeds saved.',
                  style: SunReaderTheme.editorialTitle(palette, size: 21),
                ),
                const SizedBox(height: 8),
                Text(
                  'Connect a local Calibre Content Server (e.g. http://10.0.2.2:8080/opds on emulator) or a public OPDS catalog.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: palette.inkMuted,
                  ),
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    SunPillButton(
                      label: 'Add Calibre / custom',
                      style: SunPillStyle.outline,
                      onTap: () => _showAddCatalogSheet(context),
                    ),
                    SunPillButton(
                      label: 'Add Standard Ebooks',
                      style: SunPillStyle.accent,
                      onTap: () => ref.read(opdsRepositoryProvider).saveCatalog(
                            const OpdsCatalog(
                              id: 'standard_ebooks',
                              name: 'Standard Ebooks',
                              baseUrl: 'https://standardebooks.org/feeds/opds',
                            ),
                          ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: catalogs.length,
          separatorBuilder: (_, _) =>
              Container(height: 1, color: palette.divider),
          itemBuilder: (_, i) {
            final cat = catalogs[i];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
              title: Text(
                cat.name,
                style: SunReaderTheme.editorialTitle(palette, size: 17),
              ),
              subtitle: Text(
                cat.baseUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
              ),
              trailing: IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: palette.inkMuted,
                ),
                onPressed: () =>
                    ref.read(opdsRepositoryProvider).deleteCatalog(cat.id),
              ),
              onTap: () => _openCatalog(cat),
            );
          },
        );
      },
    );
  }

  Widget _buildFeedBody(SunPalette palette, OpdsFeed? feed) {
    if (_loading && feed == null) {
      return Center(
        child: CircularProgressIndicator(color: palette.accent),
      );
    }
    if (feed == null) {
      return Center(
        child: Text(
          'Could not load feed.',
          style: TextStyle(color: palette.inkMuted),
        ),
      );
    }

    return Column(
      children: [
        if (feed.searchTemplateHref != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _runSearch,
                    style: TextStyle(fontSize: 14, color: palette.ink),
                    decoration: SunReaderTheme.inputDecoration(
                      palette,
                      hintText: 'Search catalog…',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: palette.inkMuted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SunPillButton(
                  label: 'Search',
                  compact: true,
                  onTap: () => _runSearch(_searchController.text),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            itemCount: feed.entries.length + (feed.nextPageHref != null ? 1 : 0),
            separatorBuilder: (_, _) =>
                Container(height: 1, color: palette.divider),
            itemBuilder: (_, index) {
              if (index == feed.entries.length) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: SunPillButton(
                    label: 'Next page',
                    trailingIcon: Icons.arrow_forward_rounded,
                    style: SunPillStyle.outline,
                    expand: true,
                    onTap: () => _loadUrl(Uri.parse(feed.nextPageHref!)),
                  ),
                );
              }

              final entry = feed.entries[index];
              if (entry.isCatalogFolder) {
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  title: Text(
                    entry.title,
                    style: SunReaderTheme.editorialTitle(palette, size: 16.5),
                  ),
                  subtitle: entry.summary != null
                      ? Text(
                          entry.summary!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.inkMuted,
                          ),
                        )
                      : null,
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.inkMuted,
                  ),
                  onTap: () => _loadUrl(Uri.parse(entry.navigationHref!)),
                );
              }

              final primaryLink = entry.links.firstOrNull;
              final isDownloading = _downloadingEntryId == entry.id;
              final isSaved = _downloadedIds.contains(entry.id);
              final coverRadius = BorderRadius.circular(palette.isEInk ? 1 : 4);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (entry.coverHref != null) ...[
                      SizedBox(
                        width: 50,
                        height: 75,
                        child: ClipRRect(
                          borderRadius: coverRadius,
                          child: Container(
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated,
                              borderRadius: coverRadius,
                              border: Border.all(
                                color: palette.divider,
                                width: 0.75,
                              ),
                            ),
                            child: Image.network(
                              entry.coverHref!,
                              fit: BoxFit.cover,
                              headers: _imageHeaders(_activeCatalog),
                              errorBuilder: (_, _, _) =>
                                  ColoredBox(color: palette.surfaceElevated),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: SunReaderTheme.editorialTitle(
                              palette,
                              size: 16.5,
                            ),
                          ),
                          if (entry.authors.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              entry.authors.join(', '),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.inkMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (isDownloading)
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: palette.accent,
                                  ),
                                )
                              else if (isSaved)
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
                                    'Added to library',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: palette.accent,
                                    ),
                                  ),
                                )
                              else if (primaryLink != null)
                                for (final link in entry.links.take(3))
                                  SunPillButton(
                                    label: 'Get ${link.shortFormatLabel}',
                                    style: SunPillStyle.outline,
                                    compact: true,
                                    onTap: () => _downloadEntry(entry, link),
                                  ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Map<String, String>? _imageHeaders(OpdsCatalog? catalog) {
    final user = catalog?.username;
    final pass = catalog?.password;
    if (user == null || user.isEmpty || pass == null) return null;
    final token = base64Encode(utf8.encode('$user:$pass'));
    return {'Authorization': 'Basic $token'};
  }

  void _showAddCatalogSheet(BuildContext context) {
    final nameCtrl = TextEditingController(text: 'Calibre Server');
    final urlCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String? formError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final palette = sheetCtx.sunPalette;
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SunSheet(
              subtitle: 'OPDS Catalog',
              title: 'Add Feed',
              avoidKeyboard: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: TextStyle(color: palette.ink),
                    decoration: SunReaderTheme.inputDecoration(
                      palette,
                      labelText: 'Name',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    keyboardType: TextInputType.url,
                    style: TextStyle(color: palette.ink),
                    decoration: SunReaderTheme.inputDecoration(
                      palette,
                      labelText: 'OPDS Feed URL',
                      hintText: 'http://192.168.0.2:8080/opds',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'You can enter host:port or host:port/opds; http:// and Calibre /opds are handled automatically.',
                    style: TextStyle(fontSize: 11.5, color: palette.inkMuted),
                  ),
                  if (formError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      formError!,
                      style: TextStyle(fontSize: 12, color: palette.accent),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: userCtrl,
                          style: TextStyle(color: palette.ink),
                          decoration: SunReaderTheme.inputDecoration(
                            palette,
                            labelText: 'Username (optional)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: passCtrl,
                          obscureText: true,
                          style: TextStyle(color: palette.ink),
                          decoration: SunReaderTheme.inputDecoration(
                            palette,
                            labelText: 'Password (optional)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SunPillButton(
                    label: 'Save catalog',
                    expand: true,
                    onTap: () async {
                      final name = nameCtrl.text.trim();
                      final rawUrl = urlCtrl.text.trim();
                      if (name.isEmpty || rawUrl.isEmpty) {
                        setSheetState(
                          () => formError = 'Please enter both name and URL.',
                        );
                        return;
                      }
                      late final Uri normalized;
                      try {
                        normalized = OpdsClient.normalizeFeedUri(rawUrl);
                      } catch (e) {
                        setSheetState(() => formError = e.toString());
                        return;
                      }
                      final id = 'cat_${DateTime.now().microsecondsSinceEpoch}';
                      await ref.read(opdsRepositoryProvider).saveCatalog(
                            OpdsCatalog(
                              id: id,
                              name: name,
                              baseUrl: normalized.toString(),
                              username: userCtrl.text.trim().isEmpty
                                  ? null
                                  : userCtrl.text.trim(),
                              password:
                                  passCtrl.text.isEmpty ? null : passCtrl.text,
                            ),
                          );
                      if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
