import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../domain/book.dart';
import 'tactile_press.dart';

class CurrentlyReadingBanner extends StatelessWidget {
  const CurrentlyReadingBanner({
    super.key,
    required this.book,
    required this.onOpen,
  });

  final Book book;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final percent = (book.progression * 100).round();

    return TactilePress(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.isEInk
              ? palette.surfacePaperWhite
              : palette.surfaceElevated.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 18),
          border: palette.isEInk ? Border.all(color: palette.divider) : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 82,
              child: SunBookCover(book: book),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Currently reading',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.accent,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: SunReaderTheme.editorialTitle(
                      palette,
                      size: 19,
                      height: 1.2,
                    ),
                  ),
                  if (book.authors.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      book.authors,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: palette.inkMuted),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            height: 2,
                            color: palette.divider,
                            alignment: Alignment.centerLeft,
                            child: book.progression > 0
                                ? FractionallySizedBox(
                                    widthFactor:
                                        book.progression.clamp(0.03, 1.0),
                                    child: ColoredBox(
                                      color: palette.accent,
                                      child: const SizedBox.expand(),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$percent%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SunPillButton(
                        label: 'Continue reading',
                        trailingIcon: Icons.arrow_forward_rounded,
                        compact: true,
                        onTap: onOpen,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        book.format.name.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
