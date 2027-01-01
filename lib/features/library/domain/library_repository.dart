import '../../reader/domain/locator.dart';
import 'book.dart';

abstract interface class LibraryRepository {
  Stream<List<Book>> watchBooks();
  Future<Book?> getBook(String id);
  Future<void> upsertBook(Book book);
  Future<void> markOpened(String bookId);
  Future<void> deleteBook(String id);
  Future<ReaderLocator?> getLastLocator(String bookId);
  Future<void> saveLocator(String bookId, ReaderLocator locator);
}
