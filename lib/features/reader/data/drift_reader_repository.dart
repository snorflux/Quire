import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/storage/app_database.dart' as db;
import '../domain/annotation.dart';
import '../domain/locator.dart';
import '../domain/reader_preferences.dart';
import '../domain/reader_repository.dart';
import '../domain/typography_profile.dart';

class DriftReaderRepository implements ReaderRepository {
  DriftReaderRepository(this._database);

  final db.AppDatabase _database;
  static const defaultProfileId = 'default';

  Future<File> get _prefsFile async {
    final base = await getApplicationSupportDirectory();
    return File(p.join(base.path, 'reader_preferences.json'));
  }

  @override
  Future<TypographyProfile> getProfileForBook(String bookId) async {
    final bookRow = await (_database.select(_database.books)
          ..where((t) => t.id.equals(bookId)))
        .getSingleOrNull();
    final targetId = bookRow?.typographyProfileId ?? defaultProfileId;
    final profileRow = await (_database.select(_database.typographyProfiles)
          ..where((t) => t.id.equals(targetId)))
        .getSingleOrNull();
    if (profileRow != null) {
      return TypographyProfile.fromJson(
        jsonDecode(profileRow.payloadJson) as Map<String, dynamic>,
      );
    }

    // Fallback to global default profile if per-book id wasn't found.
    if (targetId != defaultProfileId) {
      final fallback = await (_database.select(_database.typographyProfiles)
            ..where((t) => t.id.equals(defaultProfileId)))
          .getSingleOrNull();
      if (fallback != null) {
        return TypographyProfile.fromJson(
          jsonDecode(fallback.payloadJson) as Map<String, dynamic>,
        );
      }
    }
    return const TypographyProfile(id: defaultProfileId, name: 'Default');
  }

  @override
  Future<void> saveProfile(
    TypographyProfile profile, {
    String? attachToBookId,
  }) async {
    await _database.into(_database.typographyProfiles).insertOnConflictUpdate(
          db.TypographyProfilesCompanion.insert(
            id: profile.id,
            name: profile.name,
            payloadJson: jsonEncode(profile.toJson()),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    if (attachToBookId != null) {
      await (_database.update(_database.books)
            ..where((t) => t.id.equals(attachToBookId)))
          .write(db.BooksCompanion(typographyProfileId: Value(profile.id)));
    }
  }

  @override
  Future<ReaderPreferences> loadPreferences() async {
    final file = await _prefsFile;
    if (!await file.exists()) return const ReaderPreferences();
    try {
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return ReaderPreferences.fromJson(json);
    } catch (_) {
      return const ReaderPreferences();
    }
  }

  @override
  Future<void> savePreferences(ReaderPreferences prefs) async {
    final file = await _prefsFile;
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(prefs.toJson()), flush: true);
  }

  @override
  Stream<List<ReaderAnnotation>> watchBookmarks(String bookId) =>
      _watchKind(bookId, AnnotationKind.bookmark);

  @override
  Stream<List<ReaderAnnotation>> watchHighlights(String bookId) =>
      _watchKind(bookId, AnnotationKind.highlight);

  Stream<List<ReaderAnnotation>> _watchKind(
    String bookId,
    AnnotationKind kind,
  ) {
    final query = (_database.select(_database.annotations)
          ..where(
            (t) =>
                t.bookId.equals(bookId) &
                t.kind.equals(kind.name) &
                t.deletedAt.isNull(),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]));

    return query.watch().map(
          (rows) => rows.map(_mapAnnotation).toList(growable: false),
        );
  }

  @override
  Future<bool> toggleBookmark(String bookId, ReaderLocator locator) async {
    final existing = await (_database.select(_database.annotations)
          ..where(
            (t) =>
                t.bookId.equals(bookId) &
                t.kind.equals(AnnotationKind.bookmark.name) &
                t.deletedAt.isNull(),
          ))
        .get();

    final match = existing.where((row) {
      final saved = ReaderLocator.fromJson(
        jsonDecode(row.locatorJson) as Map<String, dynamic>,
      );
      if (locator.position != null && saved.position != null) {
        return saved.position == locator.position;
      }
      return saved.href == locator.href &&
          (saved.totalProgression - locator.totalProgression).abs() < 0.004;
    }).firstOrNull;

    final now = DateTime.now().toUtc();
    if (match != null) {
      await (_database.update(_database.annotations)
            ..where((t) => t.id.equals(match.id)))
          .write(db.AnnotationsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ));
      return false;
    }

    final id = 'bm_${bookId}_${now.microsecondsSinceEpoch}';
    await _database.into(_database.annotations).insert(
          db.AnnotationsCompanion.insert(
            id: id,
            bookId: bookId,
            kind: AnnotationKind.bookmark.name,
            locatorJson: jsonEncode(locator.toJson()),
            note: Value(locator.title),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return true;
  }

  @override
  Future<ReaderAnnotation> saveHighlight(
    String bookId,
    ReaderLocator locator, {
    String? note,
    int colorArgb = 0x99FFD54F,
  }) async {
    final now = DateTime.now().toUtc();
    final id = 'hl_${bookId}_${now.microsecondsSinceEpoch}';
    await _database.into(_database.annotations).insert(
          db.AnnotationsCompanion.insert(
            id: id,
            bookId: bookId,
            kind: AnnotationKind.highlight.name,
            locatorJson: jsonEncode(locator.toJson()),
            note: Value(note),
            colorArgb: Value(colorArgb),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return ReaderAnnotation(
      id: id,
      bookId: bookId,
      kind: AnnotationKind.highlight,
      locator: locator,
      note: note,
      colorArgb: colorArgb,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<void> updateAnnotation(
    String annotationId, {
    String? note,
    int? colorArgb,
  }) {
    final now = DateTime.now().toUtc();
    return (_database.update(_database.annotations)
          ..where((t) => t.id.equals(annotationId)))
        .write(
      db.AnnotationsCompanion(
        note: note != null ? Value(note) : const Value.absent(),
        colorArgb: colorArgb != null ? Value(colorArgb) : const Value.absent(),
        updatedAt: Value(now),
      ),
    );
  }

  @override
  Future<void> deleteAnnotation(String annotationId) {
    final now = DateTime.now().toUtc();
    return (_database.update(_database.annotations)
          ..where((t) => t.id.equals(annotationId)))
        .write(db.AnnotationsCompanion(
      deletedAt: Value(now),
      updatedAt: Value(now),
    ));
  }

  @override
  Future<List<ReaderAnnotation>> listAllAnnotationsIncludingDeleted(
    String bookId,
  ) async {
    final rows = await (_database.select(_database.annotations)
          ..where((t) => t.bookId.equals(bookId)))
        .get();
    return rows.map(_mapAnnotation).toList(growable: false);
  }

  @override
  Future<void> upsertSyncedAnnotation(ReaderAnnotation annotation) {
    return _database.into(_database.annotations).insertOnConflictUpdate(
          db.AnnotationsCompanion.insert(
            id: annotation.id,
            bookId: annotation.bookId,
            kind: annotation.kind.name,
            locatorJson: jsonEncode(annotation.locator.toJson()),
            note: Value(annotation.note),
            colorArgb: Value(annotation.colorArgb),
            createdAt: annotation.createdAt,
            updatedAt: annotation.updatedAt,
            deletedAt: Value(annotation.deletedAt),
          ),
        );
  }

  ReaderAnnotation _mapAnnotation(db.Annotation row) => ReaderAnnotation(
        id: row.id,
        bookId: row.bookId,
        kind: AnnotationKind.values.byName(row.kind),
        locator: ReaderLocator.fromJson(
          jsonDecode(row.locatorJson) as Map<String, dynamic>,
        ),
        note: row.note,
        colorArgb: row.colorArgb,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
