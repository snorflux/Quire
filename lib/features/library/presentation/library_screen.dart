import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/theme/sun_reader_theme.dart';
import '../../reader/domain/typography_profile.dart';
import '../domain/book.dart';
import 'library_controller.dart';
import 'widgets/book_inspector_sheet.dart';
import 'widgets/currently_reading_banner.dart';
import 'widgets/font_vault_sheet.dart';
import 'widgets/stacked_group_covers.dart';
import 'widgets/tactile_press.dart';

enum _ImportAction { files, folder }

enum _OverflowAction {
  fonts,
  opds,
  sync,
  themePaper,
  themeSepia,
  themeNight,
  themeEInk,
}

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _scrollController = ScrollController();
  static const double _directoryRowHeight = 86.0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final ui = ref.watch(libraryUiProvider);
    final prefs = ref.watch(readerPreferencesProvider);
    final allBooks = ref.watch(libraryBooksProvider).value ?? const <Book>[];
    final groupedAsync = ref.watch(groupedLibraryBooksProvider);
    final activeBook = allBooks.where((b) => b.lastOpenedAt != null).firstOrNull;
    final animDuration =
        palette.isEInk ? Duration.zero : const Duration(milliseconds: 200);

    return PopScope(
      canPop: ui.selectedGroup == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && ui.selectedGroup != null) {
          ref.read(libraryUiProvider.notifier).selectGroup(null);
        }
      },
      child: Scaffold(
        backgroundColor: palette.canvasWarm,
        body: SafeArea(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: _LibraryHeader(
                  volumeCount: allBooks.length,
                  searchVisible: ui.searchVisible,
                  activeThemeMode: prefs.themeMode,
                  isEInk: prefs.eInkMode,
                  onToggleSearch: () =>
                      ref.read(libraryUiProvider.notifier).toggleSearch(),
                  onImportFiles: () =>
                      ref.read(libraryUiProvider.notifier).pickAndImport(),
                  onImportFolder: () =>
                      ref.read(libraryUiProvider.notifier).pickAndImportFolder(),
                  onOpenFonts: () => _showFontVault(context),
                  onOpenOpds: () =>
                      Navigator.of(context).pushNamed(AppRoutes.opds),
                  onOpenSync: () =>
                      Navigator.of(context).pushNamed(AppRoutes.sync),
                  onSelectTheme: (mode) => ref
                      .read(readerPreferencesProvider.notifier)
                      .update(prefs.copyWith(themeMode: mode, eInkMode: false)),
                  onToggleEInk: () =>
                      ref.read(readerPreferencesProvider.notifier).toggleEInk(),
                ),
              ),
              SliverToBoxAdapter(
                child: AnimatedSize(
                  duration: animDuration,
                  curve: Curves.easeOutCubic,
                  child: ui.searchVisible
                      ? _SearchStrip(
                          initialQuery: ui.query,
                          onChanged: (q) =>
                              ref.read(libraryUiProvider.notifier).setQuery(q),
                          onClose: () {
                            ref.read(libraryUiProvider.notifier).setQuery('');
                            ref.read(libraryUiProvider.notifier).toggleSearch();
                          },
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              if (ui.isImporting)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceElevated,
                        borderRadius:
                            BorderRadius.circular(palette.isEInk ? 2 : 12),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Indexing volumes and extracting covers…',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (activeBook != null &&
                  ui.query.isEmpty &&
                  ui.formatFilter == null &&
                  ui.groupMode == LibraryGroupMode.none)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: CurrentlyReadingBanner(
                      book: activeBook,
                      onOpen: () => _openBook(context, activeBook),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: _FilterAndViewBar(
                  ui: ui,
                  onSelectFormat: (f) =>
                      ref.read(libraryUiProvider.notifier).setFormatFilter(f),
                  onToggleView: () =>
                      ref.read(libraryUiProvider.notifier).toggleViewMode(),
                  onCycleGroup: () =>
                      ref.read(libraryUiProvider.notifier).cycleGroupMode(),
                  onCycleSort: () =>
                      ref.read(libraryUiProvider.notifier).cycleSortOrder(),
                ),
              ),
              ...groupedAsync.when(
                loading: () => const [
                  SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (err, _) => [
                  SliverFillRemaining(
                    child: Center(child: Text('Archive error: $err')),
                  ),
                ],
                data: (groups) {
                  final totalShown =
                      groups.fold(0, (sum, g) => sum + g.books.length);
                  if (totalShown == 0) {
                    return [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyReadingRoom(
                          hasFilter:
                              ui.query.isNotEmpty || ui.formatFilter != null,
                          onImportFiles: () => ref
                              .read(libraryUiProvider.notifier)
                              .pickAndImport(),
                          onImportFolder: () => ref
                              .read(libraryUiProvider.notifier)
                              .pickAndImportFolder(),
                        ),
                      ),
                    ];
                  }

                  if (ui.groupMode != LibraryGroupMode.none &&
                      ui.selectedGroup == null) {
                    return _buildGroupDirectorySlivers(groups, ui.groupMode);
                  }

                  final activeGroup = ui.selectedGroup == null
                      ? groups.first
                      : groups.firstWhere(
                          (g) => g.label == ui.selectedGroup,
                          orElse: () => BookGroup(
                            label: ui.selectedGroup!,
                            books: const [],
                          ),
                        );

                  return [
                    if (ui.selectedGroup != null)
                      SliverToBoxAdapter(
                        child: _GroupDrilldownBar(
                          mode: ui.groupMode,
                          group: activeGroup,
                          onBack: () => ref
                              .read(libraryUiProvider.notifier)
                              .selectGroup(null),
                        ),
                      ),
                    ..._buildBookCollectionSlivers(
                      activeGroup.books,
                      ui.viewMode,
                      palette,
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGroupDirectorySlivers(
    List<BookGroup> groups,
    LibraryGroupMode mode,
  ) {
    final palette = context.sunPalette;
    final letterOffsets = _computeLetterOffsets(groups);
    final kindLabel = mode == LibraryGroupMode.series ? 'series' : 'authors';

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
          child: Text(
            '${groups.length} $kindLabel',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: palette.inkMuted,
            ),
          ),
        ),
      ),
      if (letterOffsets.length > 3)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _AlphaJumpBar(
              letters: letterOffsets.keys.toList(growable: false),
              onJump: (letter) {
                final idx = letterOffsets[letter]!;
                final target = 140.0 + idx * _directoryRowHeight;
                final maxScroll = _scrollController.position.maxScrollExtent;
                _scrollController.animateTo(
                  target.clamp(0.0, maxScroll),
                  duration: palette.isEInk
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                );
              },
            ),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 28),
        sliver: SliverFixedExtentList(
          itemExtent: _directoryRowHeight,
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final group = groups[index];
              return _GroupDirectoryRow(
                group: group,
                onTap: () {
                  _scrollController.jumpTo(0);
                  ref.read(libraryUiProvider.notifier).selectGroup(group.label);
                },
              );
            },
            childCount: groups.length,
          ),
        ),
      ),
    ];
  }

  Map<String, int> _computeLetterOffsets(List<BookGroup> groups) {
    final map = <String, int>{};
    for (var i = 0; i < groups.length; i++) {
      final label = groups[i].label.trim();
      if (label.isEmpty) continue;
      final first = label[0].toUpperCase();
      final bucket = RegExp(r'[A-Z]').hasMatch(first) ? first : '#';
      map.putIfAbsent(bucket, () => i);
    }
    return map;
  }

  List<Widget> _buildBookCollectionSlivers(
    List<Book> books,
    LibraryViewMode viewMode,
    SunPalette palette,
  ) {
    if (viewMode == LibraryViewMode.ledger) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          sliver: SliverList.separated(
            itemCount: books.length,
            separatorBuilder: (_, _) =>
                Container(height: 1, color: palette.divider),
            itemBuilder: (context, index) {
              final book = books[index];
              return _LedgerRow(
                book: book,
                onTap: () => _openBook(context, book),
                onInspect: () => _showBookInspector(context, book),
              );
            },
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 175,
            mainAxisSpacing: 22,
            crossAxisSpacing: 18,
            childAspectRatio: 0.56,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final book = books[index];
              return _ShelfBookTile(
                book: book,
                onTap: () => _openBook(context, book),
                onLongPress: () => _showBookInspector(context, book),
              );
            },
            childCount: books.length,
          ),
        ),
      ),
    ];
  }

  void _openBook(BuildContext context, Book book) {
    Navigator.of(context).pushNamed(AppRoutes.reader, arguments: book);
  }

  void _showFontVault(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const FontVaultSheet(),
    );
  }

  void _showBookInspector(BuildContext context, Book book) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => BookInspectorSheet(
        book: book,
        onOpen: () {
          Navigator.of(sheetCtx).pop();
          _openBook(context, book);
        },
        onDelete: () async {
          Navigator.of(sheetCtx).pop();
          await ref.read(libraryUiProvider.notifier).deleteBook(book);
        },
      ),
    );
  }
}

class _LibraryHeader extends StatelessWidget {
  const _LibraryHeader({
    required this.volumeCount,
    required this.searchVisible,
    required this.activeThemeMode,
    required this.isEInk,
    required this.onToggleSearch,
    required this.onImportFiles,
    required this.onImportFolder,
    required this.onOpenFonts,
    required this.onOpenOpds,
    required this.onOpenSync,
    required this.onSelectTheme,
    required this.onToggleEInk,
  });

  final int volumeCount;
  final bool searchVisible;
  final ReaderThemeMode activeThemeMode;
  final bool isEInk;
  final VoidCallback onToggleSearch;
  final VoidCallback onImportFiles;
  final VoidCallback onImportFolder;
  final VoidCallback onOpenFonts;
  final VoidCallback onOpenOpds;
  final VoidCallback onOpenSync;
  final ValueChanged<ReaderThemeMode> onSelectTheme;
  final VoidCallback onToggleEInk;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final countText = volumeCount == 1 ? '1 volume' : '$volumeCount volumes';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 10, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Quire',
                  style: SunReaderTheme.editorialTitle(
                    palette,
                    size: 28,
                    height: 1.12,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  countText,
                  style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Search library',
            icon: Icon(
              searchVisible ? Icons.search_off_rounded : Icons.search_rounded,
              color: searchVisible ? palette.accent : palette.ink,
            ),
            onPressed: onToggleSearch,
          ),
          PopupMenuButton<_ImportAction>(
            tooltip: 'Import books',
            icon: Icon(Icons.add_rounded, color: palette.ink),
            onSelected: (action) {
              switch (action) {
                case _ImportAction.files:
                  onImportFiles();
                case _ImportAction.folder:
                  onImportFolder();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _ImportAction.files,
                child: Row(
                  children: [
                    Icon(Icons.menu_book_outlined, size: 18, color: palette.ink),
                    const SizedBox(width: 10),
                    Text('Select files', style: TextStyle(color: palette.ink)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _ImportAction.folder,
                child: Row(
                  children: [
                    Icon(Icons.folder_open_outlined, size: 18, color: palette.ink),
                    const SizedBox(width: 10),
                    Text('Import folder', style: TextStyle(color: palette.ink)),
                  ],
                ),
              ),
            ],
          ),
          PopupMenuButton<_OverflowAction>(
            tooltip: 'More options',
            icon: Icon(Icons.more_horiz_rounded, color: palette.ink),
            onSelected: (action) {
              switch (action) {
                case _OverflowAction.fonts:
                  onOpenFonts();
                case _OverflowAction.opds:
                  onOpenOpds();
                case _OverflowAction.sync:
                  onOpenSync();
                case _OverflowAction.themePaper:
                  onSelectTheme(ReaderThemeMode.paper);
                case _OverflowAction.themeSepia:
                  onSelectTheme(ReaderThemeMode.sepia);
                case _OverflowAction.themeNight:
                  onSelectTheme(ReaderThemeMode.night);
                case _OverflowAction.themeEInk:
                  onToggleEInk();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _OverflowAction.fonts,
                child: Row(
                  children: [
                    Icon(Icons.text_fields_rounded, size: 18, color: palette.ink),
                    const SizedBox(width: 10),
                    Text('Typeface Vault', style: TextStyle(color: palette.ink)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _OverflowAction.opds,
                child: Row(
                  children: [
                    Icon(Icons.public_outlined, size: 18, color: palette.ink),
                    const SizedBox(width: 10),
                    Text('OPDS & Calibre', style: TextStyle(color: palette.ink)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _OverflowAction.sync,
                child: Row(
                  children: [
                    Icon(Icons.sync_rounded, size: 18, color: palette.ink),
                    const SizedBox(width: 10),
                    Text(
                      'Sync & Watched Folder',
                      style: TextStyle(color: palette.ink),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              _themeMenuItem(
                palette,
                value: _OverflowAction.themePaper,
                label: 'Paper theme',
                selected: !isEInk && activeThemeMode == ReaderThemeMode.paper,
              ),
              _themeMenuItem(
                palette,
                value: _OverflowAction.themeSepia,
                label: 'Sepia theme',
                selected: !isEInk && activeThemeMode == ReaderThemeMode.sepia,
              ),
              _themeMenuItem(
                palette,
                value: _OverflowAction.themeNight,
                label: 'Night theme',
                selected: !isEInk && activeThemeMode == ReaderThemeMode.night,
              ),
              _themeMenuItem(
                palette,
                value: _OverflowAction.themeEInk,
                label: 'E-Ink high contrast',
                selected: isEInk,
              ),
            ],
          ),
        ],
      ),
    );
  }

  PopupMenuItem<_OverflowAction> _themeMenuItem(
    SunPalette palette, {
    required _OverflowAction value,
    required String label,
    required bool selected,
  }) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(
            selected ? Icons.check_rounded : Icons.circle_outlined,
            size: 16,
            color: selected ? palette.accent : palette.inkMuted,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: palette.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchStrip extends StatelessWidget {
  const _SearchStrip({
    required this.initialQuery,
    required this.onChanged,
    required this.onClose,
  });

  final String initialQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: TextFormField(
        initialValue: initialQuery,
        autofocus: true,
        onChanged: onChanged,
        style: TextStyle(fontSize: 14, color: palette.ink),
        decoration: SunReaderTheme.inputDecoration(
          palette,
          hintText: 'Filter by title, author, or series…',
          prefixIcon: Icon(Icons.search_rounded, size: 18, color: palette.inkMuted),
          suffixIcon: IconButton(
            icon: Icon(Icons.close_rounded, size: 18, color: palette.inkMuted),
            onPressed: onClose,
          ),
        ),
      ),
    );
  }
}

class _FilterAndViewBar extends StatelessWidget {
  const _FilterAndViewBar({
    required this.ui,
    required this.onSelectFormat,
    required this.onToggleView,
    required this.onCycleGroup,
    required this.onCycleSort,
  });

  final LibraryUiState ui;
  final ValueChanged<BookFormat?> onSelectFormat;
  final VoidCallback onToggleView;
  final VoidCallback onCycleGroup;
  final VoidCallback onCycleSort;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final sortLabel = switch (ui.sortOrder) {
      LibrarySortOrder.recent => 'Recent',
      LibrarySortOrder.title => 'Title',
      LibrarySortOrder.author => 'Author',
    };
    final groupLabel = switch (ui.groupMode) {
      LibraryGroupMode.none => 'All books',
      LibraryGroupMode.author => 'Authors',
      LibraryGroupMode.series => 'Series',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 14, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FormatTab(
                        label: 'All',
                        selected: ui.formatFilter == null,
                        onTap: () => onSelectFormat(null),
                      ),
                      for (final format in BookFormat.values) ...[
                        const SizedBox(width: 16),
                        _FormatTab(
                          label: format.name.toUpperCase(),
                          selected: ui.formatFilter == format,
                          onTap: () => onSelectFormat(format),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: ui.viewMode == LibraryViewMode.shelf
                    ? 'Switch to Ledger'
                    : 'Switch to Shelf',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  ui.viewMode == LibraryViewMode.shelf
                      ? Icons.format_list_bulleted_rounded
                      : Icons.grid_view_rounded,
                  size: 19,
                  color: palette.inkMuted,
                ),
                onPressed: onToggleView,
              ),
              PopupMenuButton<String>(
                tooltip: 'Group & Sort',
                onSelected: (choice) {
                  if (choice == 'group') onCycleGroup();
                  if (choice == 'sort') onCycleSort();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'group',
                    child: Row(
                      children: [
                        Icon(Icons.folder_copy_outlined,
                            size: 17, color: palette.ink),
                        const SizedBox(width: 10),
                        Text(
                          'Group: $groupLabel',
                          style: TextStyle(color: palette.ink),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'sort',
                    child: Row(
                      children: [
                        Icon(Icons.swap_vert_rounded,
                            size: 17, color: palette.ink),
                        const SizedBox(width: 10),
                        Text(
                          'Sort: $sortLabel',
                          style: TextStyle(color: palette.ink),
                        ),
                      ],
                    ),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 18,
                        color: ui.groupMode != LibraryGroupMode.none
                            ? palette.accent
                            : palette.inkMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        ui.groupMode != LibraryGroupMode.none
                            ? groupLabel
                            : sortLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: ui.groupMode != LibraryGroupMode.none
                              ? palette.accent
                              : palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(height: 1, color: palette.divider),
        ],
      ),
    );
  }
}

class _FormatTab extends StatelessWidget {
  const _FormatTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: AnimatedContainer(
        duration:
            palette.isEInk ? Duration.zero : const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? palette.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.ink : palette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _ShelfBookTile extends StatelessWidget {
  const _ShelfBookTile({
    required this.book,
    required this.onTap,
    required this.onLongPress,
  });

  final Book book;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;

    return TactilePress(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SunBookCover(book: book),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 2,
              color: palette.divider,
              alignment: Alignment.centerLeft,
              child: book.progression > 0
                  ? FractionallySizedBox(
                      widthFactor: book.progression.clamp(0.03, 1.0),
                      child: ColoredBox(
                        color: palette.accent,
                        child: const SizedBox.expand(),
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 13.5,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.book,
    required this.onTap,
    required this.onInspect,
  });

  final Book book;
  final VoidCallback onTap;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final percent = (book.progression * 100).round();
    final subParts = <String>[
      book.authors.isNotEmpty ? book.authors : 'Unknown author',
      if (book.displaySeries != null)
        book.seriesIndex != null
            ? '${book.displaySeries} #${_fmtIdx(book.seriesIndex!)}'
            : book.displaySeries!,
    ];

    return TactilePress(
      onTap: onTap,
      onLongPress: onInspect,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 42,
              child: SunBookCover(book: book, compact: true),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SunReaderTheme.editorialTitle(palette, size: 15.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 24,
              child: CustomPaint(
                painter: _DottedLeaderPainter(color: palette.divider),
                size: const Size(24, 12),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$percent%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: book.progression > 0 ? palette.accent : palette.ink,
                  ),
                ),
                Text(
                  book.format.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _fmtIdx(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toString();
}

class _DottedLeaderPainter extends CustomPainter {
  const _DottedLeaderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const step = 5.0;
    final y = size.height / 2;
    for (double x = 2; x < size.width - 1; x += step) {
      canvas.drawCircle(Offset(x, y), 1.0, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DottedLeaderPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AlphaJumpBar extends StatelessWidget {
  const _AlphaJumpBar({required this.letters, required this.onJump});

  final List<String> letters;
  final ValueChanged<String> onJump;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: letters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, index) {
          final letter = letters[index];
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onJump(letter),
            child: Container(
              width: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 8),
                border: palette.isEInk
                    ? Border.all(color: palette.divider)
                    : null,
              ),
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GroupDirectoryRow extends StatelessWidget {
  const _GroupDirectoryRow({required this.group, required this.onTap});

  final BookGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final count = group.books.length;
    final unit = count == 1 ? '1 volume' : '$count volumes';
    final avgPct = (group.averageProgression * 100).round();

    return TactilePress(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.divider, width: 1)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            StackedGroupCovers(books: group.books),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SunReaderTheme.editorialTitle(palette, size: 16.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$unit · $avgPct% read',
                    style: TextStyle(
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: palette.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 2,
                      color: palette.divider,
                      alignment: Alignment.centerLeft,
                      child: group.averageProgression > 0
                          ? FractionallySizedBox(
                              widthFactor:
                                  group.averageProgression.clamp(0.03, 1.0),
                              child: ColoredBox(
                                color: palette.accent,
                                child: const SizedBox.expand(),
                              ),
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.chevron_right_rounded, size: 18, color: palette.inkMuted),
          ],
        ),
      ),
    );
  }
}

class _GroupDrilldownBar extends StatelessWidget {
  const _GroupDrilldownBar({
    required this.mode,
    required this.group,
    required this.onBack,
  });

  final LibraryGroupMode mode;
  final BookGroup group;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final backLabel =
        mode == LibraryGroupMode.series ? 'All series' : 'All authors';
    final count = group.books.length;
    final unit = count == 1 ? '1 volume' : '$count volumes';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onBack,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.arrow_back_rounded, size: 15, color: palette.accent),
                  const SizedBox(width: 5),
                  Text(
                    backLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  group.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SunReaderTheme.editorialTitle(palette, size: 22),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                unit,
                style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: palette.divider),
        ],
      ),
    );
  }
}

class _EmptyReadingRoom extends StatelessWidget {
  const _EmptyReadingRoom({
    required this.hasFilter,
    required this.onImportFiles,
    required this.onImportFolder,
  });

  final bool hasFilter;
  final VoidCallback onImportFiles;
  final VoidCallback onImportFolder;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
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
          const SizedBox(height: 18),
          Text(
            hasFilter ? 'No matching volumes.' : 'Your reading room is quiet.',
            textAlign: TextAlign.center,
            style: SunReaderTheme.editorialTitle(palette, size: 22),
          ),
          const SizedBox(height: 10),
          Text(
            hasFilter
                ? 'Clear your search or format filter to view all imported books.'
                : 'Select EPUB, CBZ, or PDF files, or import an entire folder from your device.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.5, color: palette.inkMuted),
          ),
          if (!hasFilter) ...[
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                SunPillButton(
                  label: 'Select files',
                  style: SunPillStyle.outline,
                  onTap: onImportFiles,
                ),
                SunPillButton(
                  label: 'Import folder',
                  style: SunPillStyle.accent,
                  onTap: onImportFolder,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
