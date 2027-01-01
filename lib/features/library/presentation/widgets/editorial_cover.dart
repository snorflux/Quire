import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../domain/book.dart';

/// Tactile physical-edition cover with spine crease and typographic cloth fallback.
class EditorialCover extends StatelessWidget {
  const EditorialCover({
    super.key,
    required this.book,
    this.compact = false,
  });

  final Book book;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SunBookCover(book: book, compact: compact);
  }
}
