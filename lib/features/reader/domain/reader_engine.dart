import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../library/domain/book.dart';
import 'annotation.dart';
import 'locator.dart';
import 'typography_profile.dart';

class TocEntry {
  const TocEntry({
    required this.title,
    required this.href,
    this.children = const [],
  });

  final String title;
  final String href;
  final List<TocEntry> children;
}

class ReaderSearchResult {
  const ReaderSearchResult({required this.locator, required this.excerpt});

  final ReaderLocator locator;
  final String excerpt;
}

/// Format-agnostic reader contract separating UI controllers from native SDKs.
abstract interface class ReaderEngine {
  Stream<ReaderLocator> get locatorStream;
  Stream<({ReaderLocator locator, String actionId})> get highlightRequests;
  Stream<String> get annotationTaps;

  Future<void> open(Book book, {ReaderLocator? initialLocator});
  Future<void> close();
  Future<void> goToLocator(ReaderLocator locator);
  Future<void> goToHref(String href);
  Future<void> goToProgression(double progression);
  Future<void> goForward();
  Future<void> goBackward();
  Future<List<TocEntry>> tableOfContents();
  Future<List<ReaderSearchResult>> search(String query);
  Future<void> syncHighlights(List<ReaderAnnotation> highlights);

  /// Builds the platform-specific reader surface (Readium view or pdfrx viewer).
  Widget buildReaderView(BuildContext context);

  Future<void> dispose();
}

/// Reflowable & comic capability extension backed by `flutter_readium`.
abstract interface class ReflowableReaderAdapter implements ReaderEngine {
  void bindControlsNotifier(ValueNotifier<bool> notifier);

  Future<void> applyTypography(
    TypographyProfile profile, {
    ReaderThemeMode theme = ReaderThemeMode.paper,
    bool eInkMode = false,
  });

  Future<String> extractVisibleText();
}

/// Fixed-layout PDF capability extension backed by `pdfrx` (PDFium).
abstract interface class PdfReaderAdapter implements ReaderEngine {
  Listenable get viewListenable;
  ValueListenable<String?> get selectedText;
  int get currentPage;
  int get pageCount;

  Future<void> setColorInversion({required bool enabled});
  Future<void> setZoomLock({required bool locked});
  Future<void> goToPage(int oneBasedPage);
  Future<void> clearSelection();
  Future<String> extractPageText(int oneBasedPage);
}
