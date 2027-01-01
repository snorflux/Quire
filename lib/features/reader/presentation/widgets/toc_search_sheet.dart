import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../../library/domain/book.dart';
import '../../domain/reader_engine.dart';
import '../reader_controller.dart';
import 'highlight_editor_sheet.dart';

class TocSearchSheet extends ConsumerStatefulWidget {
  const TocSearchSheet({super.key, required this.book});

  final Book book;

  @override
  ConsumerState<TocSearchSheet> createState() => _TocSearchSheetState();
}

class _TocSearchSheetState extends ConsumerState<TocSearchSheet> {
  int _tab = 0; // 0 = Contents, 1 = Highlights, 2 = Bookmarks, 3 = Search
  final _searchController = TextEditingController();
  List<ReaderSearchResult> _results = const [];
  bool _searching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    if (query.trim().isEmpty) return;
    setState(() => _searching = true);
    try {
      final hits = await ref
          .read(readerSessionProvider(widget.book).notifier)
          .search(query);
      if (mounted) setState(() => _results = hits);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final session = ref.watch(readerSessionProvider(widget.book));
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    final flatToc = _flattenToc(session.toc);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return SunSheet(
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 0),
          child: Expanded(
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      _SheetPillTab(
                        label: 'Contents',
                        selected: _tab == 0,
                        onTap: () => setState(() => _tab = 0),
                      ),
                      const SizedBox(width: 8),
                      _SheetPillTab(
                        label: 'Highlights (${session.highlights.length})',
                        selected: _tab == 1,
                        onTap: () => setState(() => _tab = 1),
                      ),
                      const SizedBox(width: 8),
                      _SheetPillTab(
                        label: 'Bookmarks (${session.bookmarks.length})',
                        selected: _tab == 2,
                        onTap: () => setState(() => _tab = 2),
                      ),
                      const SizedBox(width: 8),
                      _SheetPillTab(
                        label: 'Search',
                        selected: _tab == 3,
                        onTap: () => setState(() => _tab = 3),
                      ),
                    ],
                  ),
                ),
                Container(height: 1, color: palette.divider),
                if (_tab == 3)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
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
                              hintText: 'Search inside book…',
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
                          label: 'Find',
                          compact: true,
                          onTap: () => _runSearch(_searchController.text),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: switch (_tab) {
                    0 => flatToc.isEmpty
                        ? Center(
                            child: Text(
                              'No table of contents in this file.',
                              style: TextStyle(color: palette.inkMuted),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 10,
                            ),
                            itemCount: flatToc.length,
                            separatorBuilder: (_, _) =>
                                Container(height: 1, color: palette.divider),
                            itemBuilder: (_, i) {
                              final item = flatToc[i];
                              return ListTile(
                                contentPadding: EdgeInsets.only(
                                  left: item.depth * 16.0,
                                ),
                                title: Text(
                                  item.entry.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: item.depth == 0 ? 15.5 : 14.5,
                                    color: palette.ink,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  controller.goToHref(item.entry.href);
                                },
                              );
                            },
                          ),
                    1 => session.highlights.isEmpty
                        ? Center(
                            child: Text(
                              'Select text while reading to highlight.',
                              style: TextStyle(color: palette.inkMuted),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 10,
                            ),
                            itemCount: session.highlights.length,
                            separatorBuilder: (_, _) =>
                                Container(height: 1, color: palette.divider),
                            itemBuilder: (_, i) {
                              final hl = session.highlights[i];
                              final quote =
                                  hl.locator.highlightText ?? 'Highlighted passage';
                              final pct =
                                  (hl.locator.totalProgression * 100).round();
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  controller.goToLocator(hl.locator);
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 4,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: Color(
                                            hl.colorArgb ??
                                                HighlightEditorSheet
                                                    .inkColors.first,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              quote,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'serif',
                                                fontSize: 15,
                                                height: 1.35,
                                                color: palette.ink,
                                              ),
                                            ),
                                            if (hl.note != null &&
                                                hl.note!.isNotEmpty) ...[
                                              const SizedBox(height: 5),
                                              Text(
                                                hl.note!,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontStyle: FontStyle.italic,
                                                  color: palette.inkMuted,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 4),
                                            Text(
                                              hl.locator.position != null
                                                  ? 'Page ${hl.locator.position} · $pct%'
                                                  : '$pct%',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: palette.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 17,
                                          color: palette.inkMuted,
                                        ),
                                        onPressed: () {
                                          Navigator.of(context).pop();
                                          controller.openAnnotationEditor(hl);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                    2 => session.bookmarks.isEmpty
                        ? Center(
                            child: Text(
                              'No bookmarks saved yet.',
                              style: TextStyle(color: palette.inkMuted),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 10,
                            ),
                            itemCount: session.bookmarks.length,
                            separatorBuilder: (_, _) =>
                                Container(height: 1, color: palette.divider),
                            itemBuilder: (_, i) {
                              final bm = session.bookmarks[i];
                              final pct =
                                  (bm.locator.totalProgression * 100).round();
                              final label = bm.locator.position != null
                                  ? 'Page ${bm.locator.position}'
                                  : (bm.note ?? bm.locator.title ?? 'Bookmark');
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.bookmark_rounded,
                                  size: 18,
                                  color: palette.accent,
                                ),
                                title: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 15.5,
                                    color: palette.ink,
                                  ),
                                ),
                                subtitle: Text(
                                  '$pct%',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.inkMuted,
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                    color: palette.inkMuted,
                                  ),
                                  onPressed: () =>
                                      controller.deleteAnnotation(bm.id),
                                ),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  controller.goToLocator(bm.locator);
                                },
                              );
                            },
                          ),
                    _ => _searching
                        ? Center(
                            child: CircularProgressIndicator(
                              color: palette.accent,
                            ),
                          )
                        : _results.isEmpty
                            ? Center(
                                child: Text(
                                  _searchController.text.isEmpty
                                      ? 'Enter a phrase to search.'
                                      : 'No matches found.',
                                  style: TextStyle(color: palette.inkMuted),
                                ),
                              )
                            : ListView.separated(
                                controller: scrollController,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 10,
                                ),
                                itemCount: _results.length,
                                separatorBuilder: (_, _) => Container(
                                  height: 1,
                                  color: palette.divider,
                                ),
                                itemBuilder: (_, i) {
                                  final hit = _results[i];
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      hit.excerpt,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: palette.ink,
                                      ),
                                    ),
                                    onTap: () {
                                      Navigator.of(context).pop();
                                      controller.goToLocator(hit.locator);
                                    },
                                  );
                                },
                              ),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<({TocEntry entry, int depth})> _flattenToc(
    List<TocEntry> nodes, [
    int depth = 0,
  ]) {
    final out = <({TocEntry entry, int depth})>[];
    for (final node in nodes) {
      out.add((entry: node, depth: depth));
      if (node.children.isNotEmpty) {
        out.addAll(_flattenToc(node.children, depth + 1));
      }
    }
    return out;
  }
}

class _SheetPillTab extends StatelessWidget {
  const _SheetPillTab({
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
    final radius = BorderRadius.circular(palette.isEInk ? 4 : 999);
    return InkWell(
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.ink : palette.surfaceElevated,
          borderRadius: radius,
          border: palette.isEInk ? Border.all(color: palette.divider) : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? palette.canvasWarm : palette.inkMuted,
          ),
        ),
      ),
    );
  }
}
