import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Manages app-private storage for imported books, covers, and sideloaded fonts.
class FileVault {
  Future<Directory> get _root async {
    final base = await getApplicationSupportDirectory();
    return Directory(p.join(base.path, 'vault')).create(recursive: true);
  }

  Future<Directory> get booksDir async =>
      Directory(p.join((await _root).path, 'books')).create(recursive: true);

  Future<Directory> get coversDir async =>
      Directory(p.join((await _root).path, 'covers')).create(recursive: true);

  Future<Directory> get fontsDir async =>
      Directory(p.join((await _root).path, 'fonts')).create(recursive: true);

  Future<({File file, String sha256Hex})> importBook(File source) async {
    final bytes = await source.readAsBytes();
    final hash = sha256.convert(bytes).toString();
    final ext = p.extension(source.path).toLowerCase();
    final target = File(p.join((await booksDir).path, '$hash$ext'));
    if (!await target.exists()) {
      await target.writeAsBytes(bytes, flush: true);
    }
    return (file: target, sha256Hex: hash);
  }

  Future<String> saveCover(String bookId, Uint8List bytes, String ext) async {
    final cleanExt = ext.startsWith('.') ? ext.toLowerCase() : '.$ext';
    final target = File(p.join((await coversDir).path, '$bookId$cleanExt'));
    await target.writeAsBytes(bytes, flush: true);
    return target.path;
  }

  Future<void> deleteBookFiles({required String filePath, String? coverPath}) async {
    final bookFile = File(filePath);
    if (await bookFile.exists()) await bookFile.delete();
    if (coverPath != null) {
      final coverFile = File(coverPath);
      if (await coverFile.exists()) await coverFile.delete();
    }
  }

  Future<File> importFont(File source) async {
    final ext = p.extension(source.path).toLowerCase();
    if (ext != '.ttf' && ext != '.otf') {
      throw ArgumentError.value(ext, 'source', 'Only .ttf and .otf fonts are supported');
    }
    final target = File(p.join((await fontsDir).path, p.basename(source.path)));
    return source.copy(target.path);
  }

  Future<File> saveFontBytes(
    String familyName,
    Uint8List bytes, {
    String ext = '.ttf',
  }) async {
    final safe = familyName.trim().replaceAll(RegExp(r'[^\w\s-]'), '');
    final cleanExt = ext.startsWith('.') ? ext : '.$ext';
    final target = File(p.join((await fontsDir).path, '$safe$cleanExt'));
    return target.writeAsBytes(bytes, flush: true);
  }

  Future<List<File>> listCustomFonts() async {
    final dir = await fontsDir;
    return dir
        .listSync()
        .whereType<File>()
        .where((f) {
          final ext = p.extension(f.path).toLowerCase();
          return ext == '.ttf' || ext == '.otf';
        })
        .toList(growable: false);
  }

  Future<void> deleteFont(File fontFile) async {
    if (await fontFile.exists()) await fontFile.delete();
  }
}
