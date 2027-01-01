import 'annotation.dart';
import 'locator.dart';
import 'reader_preferences.dart';
import 'typography_profile.dart';

abstract interface class ReaderRepository {
  Future<TypographyProfile> getProfileForBook(String bookId);
  Future<void> saveProfile(TypographyProfile profile, {String? attachToBookId});

  Future<ReaderPreferences> loadPreferences();
  Future<void> savePreferences(ReaderPreferences prefs);

  Stream<List<ReaderAnnotation>> watchBookmarks(String bookId);
  Stream<List<ReaderAnnotation>> watchHighlights(String bookId);
  Future<bool> toggleBookmark(String bookId, ReaderLocator locator);
  Future<ReaderAnnotation> saveHighlight(
    String bookId,
    ReaderLocator locator, {
    String? note,
    int colorArgb = 0x99FFD54F,
  });
  Future<void> updateAnnotation(
    String annotationId, {
    String? note,
    int? colorArgb,
  });
  Future<void> deleteAnnotation(String annotationId);
  Future<List<ReaderAnnotation>> listAllAnnotationsIncludingDeleted(
    String bookId,
  );
  Future<void> upsertSyncedAnnotation(ReaderAnnotation annotation);
}
