import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/storage/app_database.dart' as db;
import '../../../core/storage/file_vault.dart';
import '../../reader/domain/locator.dart';
import '../domain/book.dart';
import '../domain/library_repository.dart';

class DriftLibraryRepository implements LibraryRepository {
  DriftLibraryRepository(this._database, this._vault);

  final db.AppDatabase _database;
  final FileVault _vault;

  @override
  Stream<List<Book>> watchBooks() {
    final query = _database.select(_database.books).join([
      leftOuterJoin(
        _database.readingStates,
        _database.readingStates.bookId.equalsExp(_database.books.id),
      ),
    ])
      ..orderBy([
        OrderingTerm.desc(_database.books.lastOpenedAt),
        OrderingTerm.desc(_database.books.addedAt),
      ]);

    return query.watch().map(
          (rows) => rows
              .map(
                (r) => _mapRow(
                  r.readTable(_database.books),
                  r.readTableOrNull(_database.readingStates)?.progression ?? 0.0,
                ),
              )
              .toList(growable: false),
        );
  }

  @override
  Future<Book?> getBook(String id) async {
    final row = await (_database.select(_database.books)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    final state = await (_database.select(_database.readingStates)
          ..where((t) => t.bookId.equals(id)))
        .getSingleOrNull();
    return _mapRow(row, state?.progression ?? 0.0);
  }

  @override
  Future<void> upsertBook(Book book) {
    return _database.into(_database.books).insertOnConflictUpdate(
          db.BooksCompanion.insert(
            id: book.id,
            title: book.title,
            authors: Value(book.authors),
            series: Value(book.series),
            seriesIndex: Value(book.seriesIndex),
            format: book.format.name,
            filePath: book.filePath,
            coverPath: Value(book.coverPath),
            typographyProfileId: Value(book.typographyProfileId),
            addedAt: book.addedAt,
            lastOpenedAt: Value(book.lastOpenedAt),
          ),
        );
  }

  @override
  Future<void> markOpened(String bookId) {
    return (_database.update(_database.books)..where((t) => t.id.equals(bookId)))
        .write(db.BooksCompanion(lastOpenedAt: Value(DateTime.now().toUtc())));
  }

  @override
  Future<void> deleteBook(String id) async {
    final existing = await getBook(id);
    await (_database.delete(_database.books)..where((t) => t.id.equals(id))).go();
    if (existing != null) {
      await _vault.deleteBookFiles(
        filePath: existing.filePath,
        coverPath: existing.coverPath,
      );
    }
  }

  @override
  Future<ReaderLocator?> getLastLocator(String bookId) async {
    final row = await (_database.select(_database.readingStates)
          ..where((t) => t.bookId.equals(bookId)))
        .getSingleOrNull();
    if (row == null) return null;
    return ReaderLocator.fromJson(jsonDecode(row.locatorJson) as Map<String, dynamic>);
  }

  @override
  Future<void> saveLocator(String bookId, ReaderLocator locator) {
    return _database.into(_database.readingStates).insertOnConflictUpdate(
          db.ReadingStatesCompanion.insert(
            bookId: bookId,
            locatorJson: jsonEncode(locator.toJson()),
            progression: Value(locator.totalProgression),
            updatedAt: locator.updatedAt,
          ),
        );
  }

  Book _mapRow(db.Book row, double progression) => Book(
        id: row.id,
        title: row.title,
        authors: row.authors,
        series: row.series,
        seriesIndex: row.seriesIndex,
        format: BookFormat.values.byName(row.format),
        filePath: row.filePath,
        coverPath: row.coverPath,
        typographyProfileId: row.typographyProfileId,
        progression: progression.clamp(0.0, 1.0),
        addedAt: row.addedAt,
        lastOpenedAt: row.lastOpenedAt,
      );
}
