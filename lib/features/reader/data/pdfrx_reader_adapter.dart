import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../library/domain/book.dart';
import '../domain/annotation.dart';
import '../domain/locator.dart';
import '../domain/reader_engine.dart';

/// Adapter wrapping `pdfrx` (PDFium) for fixed-layout PDF rendering,
/// color inversion, text selection, outline TOC, search, and zoom-locking.
class PdfrxReaderAdapter extends ChangeNotifier implements PdfReaderAdapter {
  final _controller = PdfViewerController();
  final _locatorController = StreamController<ReaderLocator>.broadcast();
  final _highlightReqController =
      StreamController<({ReaderLocator locator, String actionId})>.broadcast();
  final _annotationTapController = StreamController<String>.broadcast();
  final _selectedText = ValueNotifier<String?>(null);

  String? _filePath;
  bool _invertColors = false;
  bool _zoomLocked = false;
  int _initialPage = 1;
  bool _disposed = false;

  @override
  Listenable get viewListenable => this;

  @override
  ValueListenable<String?> get selectedText => _selectedText;

  @override
  Stream<ReaderLocator> get locatorStream => _locatorController.stream;

  @override
  Stream<({ReaderLocator locator, String actionId})> get highlightRequests =>
      _highlightReqController.stream;

  @override
  Stream<String> get annotationTaps => _annotationTapController.stream;

  @override
  int get currentPage => _controller.pageNumber ?? _initialPage;

  @override
  int get pageCount => _controller.isReady ? _controller.pageCount : 0;

  @override
  Future<void> open(Book book, {ReaderLocator? initialLocator}) async {
    _filePath = book.filePath;
    _initialPage = initialLocator?.position ?? 1;
    notifyListeners();
  }

  @override
  Future<void> close() async {
    _filePath = null;
  }

  @override
  Future<void> goToLocator(ReaderLocator locator) =>
      goToPage(locator.position ?? 1);

  @override
  Future<void> goToHref(String href) async {
    final match = RegExp(r'^page:(\d+)$').firstMatch(href);
    if (match != null) {
      await goToPage(int.parse(match.group(1)!));
    }
  }

  @override
  Future<void> goToProgression(double progression) async {
    final total = pageCount;
    if (total <= 0) return;
    final target = (progression.clamp(0.0, 1.0) * total).round().clamp(1, total);
    await goToPage(target);
  }

  @override
  Future<void> goToPage(int oneBasedPage) async {
    if (_controller.isReady) {
      await _controller.goToPage(pageNumber: oneBasedPage);
    }
  }

  @override
  Future<void> goForward() async {
    final total = pageCount;
    final next = currentPage + 1;
    if (total == 0 || next <= total) await goToPage(next);
  }

  @override
  Future<void> goBackward() async {
    final prev = currentPage - 1;
    if (prev >= 1) await goToPage(prev);
  }

  @override
  Future<List<TocEntry>> tableOfContents() async {
    if (!_controller.isReady) return const [];
    final nodes = await _controller.useDocument((doc) => doc.loadOutline());
    if (nodes == null) return const [];
    return nodes.map(_mapOutlineNode).toList(growable: false);
  }

  @override
  Future<List<ReaderSearchResult>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || !_controller.isReady) return const [];

    final searcher = PdfTextSearcher(_controller);
    final completer = Completer<void>();

    void listener() {
      if (!searcher.isSearching && !completer.isCompleted) {
        completer.complete();
      }
    }

    searcher.addListener(listener);
    searcher.startTextSearch(trimmed, goToFirstMatch: false);

    try {
      await completer.future.timeout(const Duration(seconds: 6), onTimeout: () {});
      final total = pageCount;
      final path = _filePath ?? '';
      final now = DateTime.now().toUtc();

      return searcher.matches.take(60).map((m) {
        final full = m.pageText.fullText;
        final start = math.max(0, m.start - 24);
        final end = math.min(full.length, m.end + 44);
        final snippet = full.substring(start, end).replaceAll('\n', ' ').trim();
        return ReaderSearchResult(
          locator: ReaderLocator(
            href: path,
            mediaType: 'application/pdf',
            title: 'Page ${m.pageNumber}',
            position: m.pageNumber,
            totalProgression: total > 0 ? m.pageNumber / total : 0.0,
            updatedAt: now,
          ),
          excerpt: 'p.${m.pageNumber}: …$snippet…',
        );
      }).toList(growable: false);
    } finally {
      searcher.removeListener(listener);
      searcher.dispose();
    }
  }

  @override
  Future<void> syncHighlights(List<ReaderAnnotation> highlights) async {}

  @override
  Future<void> clearSelection() async {
    _selectedText.value = null;
    if (_controller.isReady) {
      await _controller.textSelectionDelegate.clearTextSelection();
    }
  }

  @override
  Future<String> extractPageText(int oneBasedPage) async {
    if (!_controller.isReady) return '';
    final text = await _controller.useDocument((doc) async {
      final idx = (oneBasedPage - 1).clamp(0, doc.pages.length - 1);
      final structured = await doc.pages[idx].loadStructuredText(
        ensureLoaded: true,
      );
      return structured.fullText;
    });
    return text ?? '';
  }

  @override
  Future<void> setColorInversion({required bool enabled}) async {
    if (_invertColors == enabled) return;
    _invertColors = enabled;
    notifyListeners();
  }

  @override
  Future<void> setZoomLock({required bool locked}) async {
    if (_zoomLocked == locked) return;
    _zoomLocked = locked;
    notifyListeners();
  }

  @override
  Widget buildReaderView(BuildContext context) {
    return ListenableBuilder(
      listenable: this,
      builder: (context, _) {
        final path = _filePath;
        if (path == null) {
          return const Center(child: CircularProgressIndicator());
        }

        final viewer = PdfViewer.file(
          path,
          controller: _controller,
          initialPageNumber: _initialPage,
          params: PdfViewerParams(
            panEnabled: !_zoomLocked,
            textSelectionParams: PdfTextSelectionParams(
              onTextSelectionChange: (selection) async {
                if (!selection.hasSelectedText) {
                  _selectedText.value = null;
                  return;
                }
                final text = await selection.getSelectedText();
                if (!_disposed) {
                  _selectedText.value =
                      text.trim().isNotEmpty ? text.trim() : null;
                }
              },
            ),
            onPageChanged: (pageNumber) {
              if (pageNumber == null || _disposed || _locatorController.isClosed) {
                return;
              }
              final total = _controller.pageCount;
              _locatorController.add(
                ReaderLocator(
                  href: path,
                  mediaType: 'application/pdf',
                  title: 'Page $pageNumber',
                  position: pageNumber,
                  totalProgression: total > 0 ? pageNumber / total : 0.0,
                  updatedAt: DateTime.now().toUtc(),
                ),
              );
            },
          ),
        );

        if (!_invertColors) return viewer;
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            -1, 0, 0, 0, 255,
            0, -1, 0, 0, 255,
            0, 0, -1, 0, 255,
            0, 0, 0, 1, 0,
          ]),
          child: viewer,
        );
      },
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await close();
    _selectedText.dispose();
    if (!_locatorController.isClosed) {
      await _locatorController.close();
    }
    if (!_highlightReqController.isClosed) {
      await _highlightReqController.close();
    }
    if (!_annotationTapController.isClosed) {
      await _annotationTapController.close();
    }
    super.dispose();
  }

  TocEntry _mapOutlineNode(PdfOutlineNode node) => TocEntry(
        title: node.title,
        href: 'page:${node.dest?.pageNumber ?? 1}',
        children: node.children.map(_mapOutlineNode).toList(growable: false),
      );
}
