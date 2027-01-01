import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../domain/book.dart';

/// Displays up to 3 overlapping mini book covers for an author or series row.
class StackedGroupCovers extends StatelessWidget {
  const StackedGroupCovers({super.key, required this.books});

  final List<Book> books;

  @override
  Widget build(BuildContext context) {
    final sample = books.take(3).toList(growable: false);

    return SizedBox(
      width: 58,
      height: 62,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          for (var i = sample.length - 1; i >= 0; i--)
            Positioned(
              left: i * 9.0,
              top: i * 2.0,
              bottom: (sample.length - 1 - i) * 2.0,
              child: SizedBox(
                width: 38,
                child: SunBookCover(book: sample[i], compact: true),
              ),
            ),
        ],
      ),
    );
  }
}
