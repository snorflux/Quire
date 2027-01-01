import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

import '../domain/book.dart';

class ExtractedBookMetadata {
  const ExtractedBookMetadata({
    required this.title,
    this.authors = '',
    this.series,
    this.seriesIndex,
    this.coverBytes,
    this.coverExt = '.jpg',
  });

  final String title;
  final String authors;
  final String? series;
  final double? seriesIndex;
  final Uint8List? coverBytes;
  final String coverExt;
}

class BookMetadataExtractor {
  Future<ExtractedBookMetadata> extract(File file, BookFormat format) async {
    final fallbackTitle = p.basenameWithoutExtension(file.path);
    try {
      return switch (format) {
        BookFormat.epub => await _extractEpub(file, fallbackTitle),
        BookFormat.cbz => await _extractCbz(file, fallbackTitle),
        BookFormat.pdf => await _extractPdf(file, fallbackTitle),
      };
    } catch (_) {
      return ExtractedBookMetadata(title: fallbackTitle);
    }
  }

  Future<ExtractedBookMetadata> _extractEpub(File file, String fallbackTitle) async {
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    return extractEpubMetadataFromArchive(archive, fallbackTitle: fallbackTitle);
  }

  /// Pure archive parser exposed for unit testing without filesystem dependencies.
  static ExtractedBookMetadata extractEpubMetadataFromArchive(
    Archive archive, {
    required String fallbackTitle,
  }) {
    final containerEntry = _findEntry(archive, 'META-INF/container.xml');
    if (containerEntry == null) return ExtractedBookMetadata(title: fallbackTitle);

    final containerDoc = XmlDocument.parse(_decodeXml(containerEntry.content));
    final opfPath = containerDoc
        .findAllElements('rootfile')
        .map((e) => e.getAttribute('full-path'))
        .whereType<String>()
        .firstOrNull;
    if (opfPath == null) return ExtractedBookMetadata(title: fallbackTitle);

    final opfEntry = _findEntry(archive, opfPath);
    if (opfEntry == null) return ExtractedBookMetadata(title: fallbackTitle);

    final opfDoc = XmlDocument.parse(_decodeXml(opfEntry.content));
    final title = opfDoc
            .findAllElements('*')
            .where((e) => e.name.local == 'title')
            .map((e) => e.innerText.trim())
            .firstWhere((t) => t.isNotEmpty, orElse: () => fallbackTitle);

    final authors = opfDoc
        .findAllElements('*')
        .where((e) => e.name.local == 'creator')
        .map((e) => e.innerText.trim())
        .where((a) => a.isNotEmpty)
        .join(', ');

    final (:series, :seriesIndex) = _extractSeries(opfDoc);

    final coverHref = _resolveCoverHref(opfDoc);
    ArchiveFile? coverEntry;
    if (coverHref != null) {
      final decodedHref = Uri.decodeFull(coverHref);
      final opfDir = p.posix.dirname(opfPath);
      final resolvedPath = opfDir == '.'
          ? decodedHref
          : p.posix.normalize(p.posix.join(opfDir, decodedHref));
      coverEntry = _findEntry(archive, resolvedPath);
    }
    coverEntry ??= _findFallbackCoverEntry(archive);

    if (coverEntry == null) {
      return ExtractedBookMetadata(
        title: title,
        authors: authors,
        series: series,
        seriesIndex: seriesIndex,
      );
    }

    final ext = p.posix.extension(coverEntry.name).isEmpty
        ? '.jpg'
        : p.posix.extension(coverEntry.name);
    return ExtractedBookMetadata(
      title: title,
      authors: authors,
      series: series,
      seriesIndex: seriesIndex,
      coverBytes: Uint8List.fromList(coverEntry.content),
      coverExt: ext,
    );
  }

  static ({String? series, double? seriesIndex}) _extractSeries(XmlDocument opfDoc) {
    final metas = opfDoc.findAllElements('*').where((e) => e.name.local == 'meta').toList();

    // 1. Calibre / EPUB 2 style: <meta name="calibre:series" content="..."/>
    String? calibreSeries;
    double? calibreIndex;
    for (final meta in metas) {
      final name = meta.getAttribute('name');
      final content = meta.getAttribute('content')?.trim();
      if (name == 'calibre:series' && content != null && content.isNotEmpty) {
        calibreSeries = content;
      } else if (name == 'calibre:series_index' && content != null) {
        calibreIndex = double.tryParse(content);
      }
    }
    if (calibreSeries != null) {
      return (series: calibreSeries, seriesIndex: calibreIndex);
    }

    // 2. EPUB 3 collection style: <meta property="belongs-to-collection" id="c01">Name</meta>
    for (final meta in metas) {
      if (meta.getAttribute('property') != 'belongs-to-collection') continue;
      final name = meta.innerText.trim();
      if (name.isEmpty) continue;
      final id = meta.getAttribute('id');
      double? index;
      var isSeries = id == null;
      if (id != null) {
        final ref = '#$id';
        for (final other in metas) {
          if (other.getAttribute('refines') != ref) continue;
          final prop = other.getAttribute('property');
          if (prop == 'collection-type' && other.innerText.trim() == 'series') {
            isSeries = true;
          } else if (prop == 'group-position') {
            index = double.tryParse(other.innerText.trim());
          }
        }
      }
      if (isSeries) return (series: name, seriesIndex: index);
    }

    return (series: null, seriesIndex: null);
  }

  static String _decodeXml(List<int> bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    return text.startsWith('\uFEFF') ? text.substring(1) : text;
  }

  static ArchiveFile? _findFallbackCoverEntry(Archive archive) {
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final base = p.posix.basenameWithoutExtension(file.name).toLowerCase();
      final ext = p.posix.extension(file.name);
      if (base == 'cover' && _isImageExt(ext)) return file;
    }
    return null;
  }

  static String? _resolveCoverHref(XmlDocument opfDoc) {
    final items = opfDoc.findAllElements('*').where((e) => e.name.local == 'item').toList();

    // 1. EPUB 3 cover-image property
    for (final item in items) {
      final props = item.getAttribute('properties') ?? '';
      if (props.split(RegExp(r'\s+')).contains('cover-image')) {
        return item.getAttribute('href');
      }
    }

    // 2. EPUB 2 <meta name="cover" content="item-id" />
    final coverMetaId = opfDoc
        .findAllElements('*')
        .where((e) => e.name.local == 'meta' && e.getAttribute('name') == 'cover')
        .map((e) => e.getAttribute('content'))
        .whereType<String>()
        .firstOrNull;
    if (coverMetaId != null) {
      for (final item in items) {
        if (item.getAttribute('id') == coverMetaId) {
          return item.getAttribute('href');
        }
      }
    }

    // 3. Heuristic fallback on manifest image items containing "cover"
    for (final item in items) {
      final mediaType = item.getAttribute('media-type') ?? '';
      final id = (item.getAttribute('id') ?? '').toLowerCase();
      final href = (item.getAttribute('href') ?? '').toLowerCase();
      if (mediaType.startsWith('image/') && (id.contains('cover') || href.contains('cover'))) {
        return item.getAttribute('href');
      }
    }
    return null;
  }

  Future<ExtractedBookMetadata> _extractCbz(File file, String fallbackTitle) async {
    final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
    final imageEntries = archive.files
        .where((f) => f.isFile && _isImageExt(p.posix.extension(f.name)))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    if (imageEntries.isEmpty) return ExtractedBookMetadata(title: fallbackTitle);
    final first = imageEntries.first;
    return ExtractedBookMetadata(
      title: fallbackTitle,
      coverBytes: Uint8List.fromList(first.content),
      coverExt: p.posix.extension(first.name),
    );
  }

  Future<ExtractedBookMetadata> _extractPdf(File file, String fallbackTitle) async {
    await pdfrxFlutterInitialize();
    final doc = await PdfDocument.openFile(file.path);
    try {
      if (doc.pages.isEmpty) return ExtractedBookMetadata(title: fallbackTitle);
      final page = doc.pages.first;
      const targetWidth = 360.0;
      final scale = targetWidth / page.width;
      final rendered = await page.render(
        fullWidth: targetWidth,
        fullHeight: page.height * scale,
      );
      if (rendered == null) return ExtractedBookMetadata(title: fallbackTitle);

      ui.Image? uiImage;
      try {
        uiImage = await rendered.createImage(pixelSizeThreshold: 600);
        final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
        return ExtractedBookMetadata(
          title: fallbackTitle,
          coverBytes: byteData?.buffer.asUint8List(),
          coverExt: '.png',
        );
      } finally {
        uiImage?.dispose();
        rendered.dispose();
      }
    } finally {
      await doc.dispose();
    }
  }

  static ArchiveFile? _findEntry(Archive archive, String path) {
    final normalized = path.toLowerCase();
    for (final file in archive.files) {
      if (file.isFile && file.name.toLowerCase() == normalized) return file;
    }
    return null;
  }

  static bool _isImageExt(String ext) =>
      const {'.jpg', '.jpeg', '.png', '.webp'}.contains(ext.toLowerCase());
}
