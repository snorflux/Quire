import 'dart:async';

import 'package:flutter_readium/flutter_readium.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/reader_css_channel.dart';
import '../../library/domain/book.dart';
import '../domain/annotation.dart';
import '../domain/locator.dart';
import '../domain/reader_engine.dart';
import '../domain/typography_profile.dart';

/// Adapter wrapping `flutter_readium` for EPUB 2/3, CBZ comics, and Media Overlays.
class ReadiumReaderAdapter implements ReflowableReaderAdapter {
  ReadiumReaderAdapter({
    FlutterReadium? readium,
    ReaderCssChannel? cssChannel,
  })  : _readium = readium ?? FlutterReadium(),
        _cssChannel = cssChannel ?? ReaderCssChannel();

  final FlutterReadium _readium;
  final ReaderCssChannel _cssChannel;
  final _locatorController = StreamController<ReaderLocator>.broadcast();
  final _highlightReqController =
      StreamController<({ReaderLocator locator, String actionId})>.broadcast();
  final _annotationTapController = StreamController<String>.broadcast();
  StreamSubscription<Locator>? _readiumLocatorSub;
  Publication? _publication;
  Locator? _initialLocator;
  ValueNotifier<bool>? _controlsNotifier;
  TypographyProfile? _activeProfile;
  String? _lastChapterHref;
  bool _disposed = false;

  Publication? get publication => _publication;
  FlutterReadium get readium => _readium;

  @override
  Stream<ReaderLocator> get locatorStream => _locatorController.stream;

  @override
  Stream<({ReaderLocator locator, String actionId})> get highlightRequests =>
      _highlightReqController.stream;

  @override
  Stream<String> get annotationTaps => _annotationTapController.stream;

  @override
  void bindControlsNotifier(ValueNotifier<bool> notifier) {
    _controlsNotifier = notifier;
  }

  @override
  Future<void> open(Book book, {ReaderLocator? initialLocator}) async {
    _publication = await _readium.openPublication(book.filePath);
    if (_disposed) {
      await _readium.closePublication();
      _publication = null;
      return;
    }

    _initialLocator = initialLocator == null
        ? null
        : Locator.fromJson(initialLocator.toJson());

    await _readiumLocatorSub?.cancel();
    _readiumLocatorSub = _readium.onTextLocatorChanged.listen((locator) {
      if (_disposed || _locatorController.isClosed) return;
      if (locator.href != _lastChapterHref) {
        _lastChapterHref = locator.href;
        unawaited(_injectActiveStyle());
      }
      _locatorController.add(
        ReaderLocator.fromJson({
          ...locator.toJson(),
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
        }),
      );
    });
  }

  @override
  Future<void> close() async {
    await _readiumLocatorSub?.cancel();
    _readiumLocatorSub = null;
    if (_publication != null) {
      await _readium.closePublication();
      _publication = null;
    }
  }

  @override
  Future<void> goToLocator(ReaderLocator locator) async {
    final target = Locator.fromJson(locator.toJson());
    if (target != null) {
      await _readium.goToLocator(target);
    }
  }

  @override
  Future<void> goToHref(String href) async {
    final pub = _publication;
    if (pub == null) return;
    final link = _findLinkByHref(pub.tableOfContents, href) ??
        _findLinkByHref(pub.readingOrder, href) ??
        Link(href: href);
    final locator = pub.locatorFromLink(link);
    if (locator != null) {
      await _readium.goToLocator(locator);
    }
  }

  @override
  Future<void> goToProgression(double progression) async {
    final pub = _publication;
    final clamped = progression.clamp(0.0, 0.999);
    if (pub == null || pub.readingOrder.isEmpty) {
      await _readium.goToProgression(clamped);
      return;
    }
    final order = pub.readingOrder;
    final scaled = clamped * order.length;
    final idx = scaled.floor().clamp(0, order.length - 1);
    final subProg = (scaled - idx).clamp(0.0, 0.99);
    final base = pub.locatorFromLink(order[idx]);
    if (base != null) {
      await _readium.goToLocator(
        base.copyWithLocations(progression: subProg, totalProgression: clamped),
      );
    }
  }

  @override
  Future<void> goForward() => _readium.goForward();

  @override
  Future<void> goBackward() => _readium.goBackward();

  @override
  Future<List<TocEntry>> tableOfContents() async {
    final pub = _publication;
    if (pub == null) return const [];
    return pub.tableOfContents.map(_mapLink).toList(growable: false);
  }

  @override
  Future<List<ReaderSearchResult>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || _publication == null) return const [];
    final results = await _readium.searchInPublication(trimmed);
    final now = DateTime.now().toUtc();
    return results.map((r) {
      final locator = ReaderLocator.fromJson({
        ...r.locator.toJson(),
        'updatedAt': now.toIso8601String(),
      });
      final excerpt = r.locator.text?.highlight ??
          r.chapterTitle ??
          r.locator.title ??
          trimmed;
      return ReaderSearchResult(locator: locator, excerpt: excerpt);
    }).toList(growable: false);
  }

  @override
  Future<void> applyTypography(
    TypographyProfile profile, {
    ReaderThemeMode theme = ReaderThemeMode.paper,
    bool eInkMode = false,
  }) async {
    _activeProfile = profile;
    final colors = _resolveColors(theme, eInkMode);
    final align = switch (profile.alignment) {
      TextAlignmentMode.justify => TextAlign.justify,
      TextAlignmentMode.left => TextAlign.left,
      TextAlignmentMode.start => TextAlign.start,
    };

    final prefs = EPUBPreferences(
      fontFamily: profile.fontFamily == 'System' ? null : profile.fontFamily,
      fontSize: profile.readiumFontScale,
      lineHeight: profile.lineHeight,
      pageMargins: profile.readiumPageMargins,
      paragraphIndent: profile.textIndentEm,
      paragraphSpacing: profile.paragraphSpacingEm,
      publisherStyles: !profile.overridePublisherStyles,
      textAlign: align,
      hyphens: profile.hyphenation == HyphenationMode.auto,
      scroll: profile.scrollMode,
      backgroundColor: colors.background,
      textColor: colors.text,
      imageFilter:
          theme == ReaderThemeMode.night ? EpubImageFilter.darken : null,
    );

    _readium.setDefaultPreferences(prefs);
    if (_publication != null) {
      await _readium.setEPUBPreferences(prefs);
      await _injectActiveStyle();
    }
  }

  Future<void> _injectActiveStyle() async {
    final profile = _activeProfile;
    if (profile == null || _disposed) return;
    await _cssChannel.injectUserStyle(
      css: profile.buildUserCss(),
      fontFamily: profile.fontFamily == 'System' ? null : profile.fontFamily,
      fontFilePath: profile.customFontPath,
    );
  }

  @override
  Future<void> syncHighlights(List<ReaderAnnotation> highlights) async {
    if (_publication == null || _disposed) return;
    final decorations = <ReaderDecoration>[];
    for (final item in highlights) {
      if (item.isDeleted || item.kind != AnnotationKind.highlight) continue;
      final loc = Locator.fromJson(item.locator.toJson());
      if (loc == null) continue;
      decorations.add(
        ReaderDecoration(
          id: item.id,
          locator: loc,
          style: ReaderDecorationStyle(
            style: DecorationStyle.highlight,
            tint: Color(item.colorArgb ?? 0x99FFD54F),
          ),
        ),
      );
    }
    await _readium.applyDecorations('sun_highlights', decorations);
  }

  @override
  Future<String> extractVisibleText() async => '';

  @override
  Widget buildReaderView(BuildContext context) {
    final publication = _publication;
    if (publication == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ReadiumReaderWidget(
      publication: publication,
      initialLocator: _initialLocator,
      shouldShowControls: _controlsNotifier,
      selectionActions: const [
        SelectionAction(id: 'highlight', title: 'Highlight'),
        SelectionAction(id: 'note', title: 'Highlight + Note'),
      ],
      onSelectionAction: (event) {
        if (_disposed || _highlightReqController.isClosed) return;
        final loc = ReaderLocator.fromJson({
          ...event.locator.toJson(),
          'text': {
            if (event.selectedText != null) 'highlight': event.selectedText,
          },
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
        });
        _highlightReqController.add((locator: loc, actionId: event.actionId));
      },
      onDecorationInteraction: (event) {
        if (_disposed || _annotationTapController.isClosed) return;
        _annotationTapController.add(event.decorationId);
      },
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _cssChannel.clearUserStyle();
    await close();
    if (!_locatorController.isClosed) {
      await _locatorController.close();
    }
    if (!_highlightReqController.isClosed) {
      await _highlightReqController.close();
    }
    if (!_annotationTapController.isClosed) {
      await _annotationTapController.close();
    }
  }

  TocEntry _mapLink(Link link) => TocEntry(
        title: link.title?.trim().isNotEmpty == true ? link.title! : link.href,
        href: link.href,
        children: link.children.map(_mapLink).toList(growable: false),
      );

  Link? _findLinkByHref(List<Link> links, String href) {
    for (final link in links) {
      if (link.href == href) return link;
      final child = _findLinkByHref(link.children, href);
      if (child != null) return child;
    }
    return null;
  }

  ({Color background, Color text}) _resolveColors(
    ReaderThemeMode theme,
    bool eInkMode,
  ) {
    if (eInkMode) {
      return theme == ReaderThemeMode.night
          ? (background: Colors.black, text: Colors.white)
          : (background: Colors.white, text: Colors.black);
    }
    return switch (theme) {
      ReaderThemeMode.paper => (
          background: const Color(0xFFFCF9F4),
          text: const Color(0xFF211D19),
        ),
      ReaderThemeMode.sepia => (
          background: const Color(0xFFF6ECD9),
          text: const Color(0xFF2B2116),
        ),
      ReaderThemeMode.night => (
          background: const Color(0xFF171614),
          text: const Color(0xFFD1CCC4),
        ),
    };
  }
}
