import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../domain/book.dart';

class BookInspectorSheet extends StatelessWidget {
  const BookInspectorSheet({
    super.key,
    required this.book,
    required this.onOpen,
    required this.onDelete,
  });

  final Book book;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final sizeMb = _formatSize(book.filePath);
    final percent = (book.progression * 100).round();

    return SunSheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 78, child: SunBookCover(book: book)),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${book.format.name.toUpperCase()} · $sizeMb · $percent% read',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      book.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: SunReaderTheme.editorialTitle(palette, size: 19.5),
                    ),
                    if (book.authors.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        book.authors,
                        style: TextStyle(fontSize: 13.5, color: palette.inkMuted),
                      ),
                    ],
                    if (book.displaySeries != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated,
                          borderRadius:
                              BorderRadius.circular(palette.isEInk ? 2 : 999),
                        ),
                        child: Text(
                          book.seriesIndex != null
                              ? '${book.displaySeries} · Book ${_formatIndex(book.seriesIndex!)}'
                              : book.displaySeries!,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(height: 1, color: palette.divider),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SunPillButton(
                  label: 'Remove',
                  style: SunPillStyle.outline,
                  expand: true,
                  onTap: onDelete,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SunPillButton(
                  label: 'Open book',
                  style: SunPillStyle.primary,
                  expand: true,
                  onTap: onOpen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatIndex(double idx) =>
      idx == idx.roundToDouble() ? idx.round().toString() : idx.toString();

  String _formatSize(String path) {
    final file = File(path);
    if (!file.existsSync()) return '—';
    final bytes = file.lengthSync();
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
