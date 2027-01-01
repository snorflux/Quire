import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../../core/platform/folder_watcher_channel.dart';
import '../../../core/storage/file_vault.dart';
import '../domain/book.dart';
import '../domain/library_repository.dart';
import 'book_metadata_extractor.dart';

/// Handles file-picker, folder batch import, OS share-sheet URIs, and backfill.
class BookImporter {
  BookImporter(
    this._vault,
    this._repository,
    this._extractor,
    this._folderChannel,
  );

  final FileVault _vault;
  final LibraryRepository _repository;
  final BookMetadataExtractor _extractor;
  final FolderWatcherChannel _folderChannel;

  static const supportedExtensions = ['epub', 'cbz', 'pdf'];

  Future<List<Book>> pickAndImport() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: supportedExtensions,
    );
    if (files.isEmpty) return const [];
    return importPaths(files.map((f) => f.path).whereType<String>());
  }

  Future<List<Book>> pickAndImportFolder() async {
    // Prefer Android SAF tree extraction so scoped storage folders (e.g. Downloads/Books) work.
    final nativePaths = await _folderChannel.pickFolderBooks();
    if (nativePaths != null) {
      if (nativePaths.isEmpty) return const [];
      return importPaths(nativePaths);
    }

    // Fallback for iOS / desktop sandboxed directory selection.
    final dirUri = await FilePicker.pickDirectory();
    if (dirUri == null) return const [];
    final paths = Directory.fromUri(dirUri)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .map((f) => f.path);
    return importPaths(paths);
  }

  Future<List<Book>> importPaths(Iterable<String> paths) async {
    final imported = <Book>[];
    for (final path in paths) {
      final ext = p.extension(path).toLowerCase().replaceFirst('.', '');
      if (!supportedExtensions.contains(ext)) continue;
      imported.add(await importFile(File(path)));
    }
    return imported;
  }

  Future<Book> importFile(File source) async {
    final stored = await _vault.importBook(source);
    final existing = await _repository.getBook(stored.sha256Hex);
    if (existing != null && _isMetadataComplete(existing)) return existing;

    return _extractAndPersist(
      id: stored.sha256Hex,
      vaultFile: stored.file,
      existing: existing,
    );
  }

  /// Extracts metadata, series & covers for existing books missing them.
  Future<void> backfillMissingMetadata() async {
    final books = await _repository.watchBooks().first;
    for (final book in books) {
      if (_isMetadataComplete(book)) continue;
      final file = File(book.filePath);
      if (!await file.exists()) continue;
      await _extractAndPersist(id: book.id, vaultFile: file, existing: book);
    }
  }

  bool _isMetadataComplete(Book book) {
    final hasCover = book.coverPath != null && File(book.coverPath!).existsSync();
    final seriesChecked = book.format != BookFormat.epub || book.series != null;
    return hasCover && seriesChecked;
  }

  Future<Book> _extractAndPersist({
    required String id,
    required File vaultFile,
    Book? existing,
  }) async {
    final format = BookFormat.fromExtension(p.extension(vaultFile.path));
    final meta = await _extractor.extract(vaultFile, format);

    String? coverPath = existing?.coverPath;
    if (meta.coverBytes != null && meta.coverBytes!.isNotEmpty) {
      coverPath = await _vault.saveCover(id, meta.coverBytes!, meta.coverExt);
    }

    final book = Book(
      id: id,
      title: meta.title,
      authors: meta.authors,
      series: meta.series ?? (format == BookFormat.epub ? '' : null),
      seriesIndex: meta.seriesIndex,
      format: format,
      filePath: vaultFile.path,
      coverPath: coverPath,
      typographyProfileId: existing?.typographyProfileId,
      progression: existing?.progression ?? 0.0,
      addedAt: existing?.addedAt ?? DateTime.now().toUtc(),
      lastOpenedAt: existing?.lastOpenedAt,
    );
    await _repository.upsertBook(book);
    return book;
  }
}
