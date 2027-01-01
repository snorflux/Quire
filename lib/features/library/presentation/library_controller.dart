import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/font_vault_service.dart';
import '../domain/book.dart';

enum LibrarySortOrder { recent, title, author }

enum LibraryViewMode { shelf, ledger }

enum LibraryGroupMode { none, author, series }

class BookGroup {
  const BookGroup({required this.label, required this.books});

  final String label;
  final List<Book> books;

  double get averageProgression {
    if (books.isEmpty) return 0.0;
    final total = books.fold<double>(0.0, (sum, b) => sum + b.progression);
    return (total / books.length).clamp(0.0, 1.0);
  }
}

class LibraryUiState {
  const LibraryUiState({
    this.query = '',
    this.searchVisible = false,
    this.formatFilter,
    this.sortOrder = LibrarySortOrder.recent,
    this.viewMode = LibraryViewMode.shelf,
    this.groupMode = LibraryGroupMode.none,
    this.selectedGroup,
    this.isImporting = false,
  });

  final String query;
  final bool searchVisible;
  final BookFormat? formatFilter;
  final LibrarySortOrder sortOrder;
  final LibraryViewMode viewMode;
  final LibraryGroupMode groupMode;
  final String? selectedGroup;
  final bool isImporting;

  LibraryUiState copyWith({
    String? query,
    bool? searchVisible,
    BookFormat? formatFilter,
    bool clearFormatFilter = false,
    LibrarySortOrder? sortOrder,
    LibraryViewMode? viewMode,
    LibraryGroupMode? groupMode,
    String? selectedGroup,
    bool clearSelectedGroup = false,
    bool? isImporting,
  }) {
    return LibraryUiState(
      query: query ?? this.query,
      searchVisible: searchVisible ?? this.searchVisible,
      formatFilter: clearFormatFilter ? null : (formatFilter ?? this.formatFilter),
      sortOrder: sortOrder ?? this.sortOrder,
      viewMode: viewMode ?? this.viewMode,
      groupMode: groupMode ?? this.groupMode,
      selectedGroup:
          clearSelectedGroup ? null : (selectedGroup ?? this.selectedGroup),
      isImporting: isImporting ?? this.isImporting,
    );
  }
}

final libraryBooksProvider = StreamProvider<List<Book>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchBooks();
});

class LibraryUiNotifier extends Notifier<LibraryUiState> {
  StreamSubscription<List<String>>? _shareSub;

  @override
  LibraryUiState build() {
    _bindShareIntent();
    unawaited(_runStartupTasks());
    ref.onDispose(() => _shareSub?.cancel());
    return const LibraryUiState();
  }

  Future<void> _runStartupTasks() async {
    await ref.read(bookImporterProvider).backfillMissingMetadata();
    final syncCfg = await ref.read(syncEngineProvider).loadConfig();
    final watchedUri = syncCfg.watchedFolderUri;
    if (watchedUri != null && watchedUri.isNotEmpty) {
      final paths = await ref
          .read(folderWatcherChannelProvider)
          .scanWatchedFolder(watchedUri);
      if (paths.isNotEmpty) {
        await ref.read(bookImporterProvider).importPaths(paths);
      }
    }
  }

  void _bindShareIntent() {
    final channel = ref.read(shareIntentChannelProvider);
    unawaited(
      channel.consumeInitialFiles().then((paths) {
        if (paths.isNotEmpty) return _importPaths(paths);
      }),
    );
    _shareSub = channel.incomingFiles.listen((paths) {
      if (paths.isNotEmpty) unawaited(_importPaths(paths));
    });
  }

  Future<int> pickAndImport() async {
    state = state.copyWith(isImporting: true);
    try {
      final imported = await ref.read(bookImporterProvider).pickAndImport();
      return imported.length;
    } finally {
      state = state.copyWith(isImporting: false);
    }
  }

  Future<int> pickAndImportFolder() async {
    state = state.copyWith(isImporting: true);
    try {
      final imported = await ref.read(bookImporterProvider).pickAndImportFolder();
      return imported.length;
    } finally {
      state = state.copyWith(isImporting: false);
    }
  }

  Future<void> _importPaths(List<String> paths) async {
    state = state.copyWith(isImporting: true);
    try {
      await ref.read(bookImporterProvider).importPaths(paths);
    } finally {
      state = state.copyWith(isImporting: false);
    }
  }

  Future<void> deleteBook(Book book) =>
      ref.read(libraryRepositoryProvider).deleteBook(book.id);

  void toggleSearch() {
    final next = !state.searchVisible;
    state = state.copyWith(searchVisible: next, query: next ? state.query : '');
  }

  void setQuery(String query) => state = state.copyWith(query: query);

  void setFormatFilter(BookFormat? format) => state = format == null
      ? state.copyWith(clearFormatFilter: true)
      : state.copyWith(formatFilter: format);

  void cycleSortOrder() {
    final values = LibrarySortOrder.values;
    final next = values[(state.sortOrder.index + 1) % values.length];
    state = state.copyWith(sortOrder: next);
  }

  void cycleGroupMode() {
    final values = LibraryGroupMode.values;
    final next = values[(state.groupMode.index + 1) % values.length];
    state = state.copyWith(groupMode: next, clearSelectedGroup: true);
  }

  void selectGroup(String? groupLabel) => state = groupLabel == null
      ? state.copyWith(clearSelectedGroup: true)
      : state.copyWith(selectedGroup: groupLabel);

  void toggleViewMode() {
    final next = state.viewMode == LibraryViewMode.shelf
        ? LibraryViewMode.ledger
        : LibraryViewMode.shelf;
    state = state.copyWith(viewMode: next);
  }
}

final libraryUiProvider = NotifierProvider<LibraryUiNotifier, LibraryUiState>(
  LibraryUiNotifier.new,
);

final filteredLibraryBooksProvider = Provider<AsyncValue<List<Book>>>((ref) {
  final booksAsync = ref.watch(libraryBooksProvider);
  final ui = ref.watch(libraryUiProvider);

  return booksAsync.whenData((books) {
    final q = ui.query.trim().toLowerCase();
    final filtered = books.where((b) {
      if (ui.formatFilter != null && b.format != ui.formatFilter) return false;
      if (q.isEmpty) return true;
      return b.title.toLowerCase().contains(q) ||
          b.authors.toLowerCase().contains(q) ||
          (b.displaySeries?.toLowerCase().contains(q) ?? false);
    }).toList();

    switch (ui.sortOrder) {
      case LibrarySortOrder.recent:
        break;
      case LibrarySortOrder.title:
        filtered.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      case LibrarySortOrder.author:
        filtered.sort((a, b) => a.authors.toLowerCase().compareTo(b.authors.toLowerCase()));
    }
    return filtered;
  });
});

final groupedLibraryBooksProvider = Provider<AsyncValue<List<BookGroup>>>((ref) {
  final booksAsync = ref.watch(filteredLibraryBooksProvider);
  final groupMode = ref.watch(libraryUiProvider.select((s) => s.groupMode));

  return booksAsync.whenData((books) => groupBooks(books, groupMode));
});

/// Pure grouping & series-index sorting helper (exposed for unit testing).
List<BookGroup> groupBooks(List<Book> books, LibraryGroupMode mode) {
  if (mode == LibraryGroupMode.none) {
    return [BookGroup(label: '', books: books)];
  }

  final buckets = <String, List<Book>>{};
  const standaloneKey = 'Standalone Volumes';

  for (final book in books) {
    final key = switch (mode) {
      LibraryGroupMode.author =>
        book.authors.trim().isNotEmpty ? book.authors.trim() : 'Unknown Author',
      LibraryGroupMode.series => book.displaySeries ?? standaloneKey,
      LibraryGroupMode.none => '',
    };
    buckets.putIfAbsent(key, () => []).add(book);
  }

  final keys = buckets.keys.toList()
    ..sort((a, b) {
      if (a == standaloneKey) return 1;
      if (b == standaloneKey) return -1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });

  return keys.map((key) {
    final items = buckets[key]!;
    if (mode == LibraryGroupMode.series && key != standaloneKey) {
      items.sort((a, b) {
        final idxA = a.seriesIndex ?? double.infinity;
        final idxB = b.seriesIndex ?? double.infinity;
        final cmp = idxA.compareTo(idxB);
        return cmp != 0
            ? cmp
            : a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    }
    return BookGroup(label: key, books: items);
  }).toList(growable: false);
}

class CustomFontsNotifier extends AsyncNotifier<List<CustomFontEntry>> {
  @override
  Future<List<CustomFontEntry>> build() =>
      ref.read(fontVaultServiceProvider).listAndRegisterFonts();

  Future<void> importFonts() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(fontVaultServiceProvider).pickAndImportFonts(),
    );
  }

  Future<void> installGoogleFont(String family) async {
    final updated = await ref
        .read(fontVaultServiceProvider)
        .installFromGoogleFonts(family);
    state = AsyncData(updated);
  }

  Future<void> deleteFont(CustomFontEntry entry) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(fontVaultServiceProvider).deleteFont(entry),
    );
  }
}

final customFontsProvider =
    AsyncNotifierProvider<CustomFontsNotifier, List<CustomFontEntry>>(
  CustomFontsNotifier.new,
);
