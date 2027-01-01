import 'locator.dart';

enum AnnotationKind { highlight, bookmark }

class ReaderAnnotation {
  const ReaderAnnotation({
    required this.id,
    required this.bookId,
    required this.kind,
    required this.locator,
    this.note,
    this.colorArgb,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String bookId;
  final AnnotationKind kind;
  final ReaderLocator locator;
  final String? note;
  final int? colorArgb;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
}
