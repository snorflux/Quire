import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/providers.dart';
import '../../../core/platform/hardware_keys_channel.dart';
import '../../library/domain/book.dart';
import '../data/pdfrx_reader_adapter.dart';
import '../data/reader_tts_service.dart';
import '../data/readium_reader_adapter.dart';
import '../domain/annotation.dart';
import '../domain/locator.dart';
import '../domain/reader_engine.dart';
import '../domain/reader_preferences.dart';
import '../domain/tts_controller.dart';
import '../domain/typography_profile.dart';
import 'widgets/page_turn_overlay.dart';

class ReaderSessionState {
  const ReaderSessionState({
    this.isReady = false,
    this.currentLocator,
    this.typography = const TypographyProfile(id: 'default', name: 'Default'),
    this.toc = const [],
    this.bookmarks = const [],
    this.highlights = const [],
    this.editingAnnotation,
    this.autoScrollActive = false,
    this.ttsState = TtsPlaybackState.idle,
    this.ttsConfig = const TtsConfig(),
    this.hudLabel,
    this.hardwareKeysSupported = false,
    this.hardwareAccelerationSupported = false,
  });

  final bool isReady;
  final ReaderLocator? currentLocator;
  final TypographyProfile typography;
  final List<TocEntry> toc;
  final List<ReaderAnnotation> bookmarks;
  final List<ReaderAnnotation> highlights;
  final ReaderAnnotation? editingAnnotation;
  final bool autoScrollActive;
  final TtsPlaybackState ttsState;
  final TtsConfig ttsConfig;
  final String? hudLabel;
  final bool hardwareKeysSupported;
  final bool hardwareAccelerationSupported;

  bool get isBookmarkedAtCurrent {
    final loc = currentLocator;
    if (loc == null) return false;
    return bookmarks.any((b) {
      if (loc.position != null && b.locator.position != null) {
        return b.locator.position == loc.position;
      }
      return b.locator.href == loc.href &&
          (b.locator.totalProgression - loc.totalProgression).abs() < 0.004;
    });
  }

  ReaderSessionState copyWith({
    bool? isReady,
    ReaderLocator? currentLocator,
    TypographyProfile? typography,
    List<TocEntry>? toc,
    List<ReaderAnnotation>? bookmarks,
    List<ReaderAnnotation>? highlights,
    ReaderAnnotation? editingAnnotation,
    bool clearEditingAnnotation = false,
    bool? autoScrollActive,
    TtsPlaybackState? ttsState,
    TtsConfig? ttsConfig,
    String? hudLabel,
    bool clearHud = false,
    bool? hardwareKeysSupported,
    bool? hardwareAccelerationSupported,
  }) {
    return ReaderSessionState(
      isReady: isReady ?? this.isReady,
      currentLocator: currentLocator ?? this.currentLocator,
      typography: typography ?? this.typography,
      toc: toc ?? this.toc,
      bookmarks: bookmarks ?? this.bookmarks,
      highlights: highlights ?? this.highlights,
      editingAnnotation: clearEditingAnnotation
          ? null
          : (editingAnnotation ?? this.editingAnnotation),
      autoScrollActive: autoScrollActive ?? this.autoScrollActive,
      ttsState: ttsState ?? this.ttsState,
      ttsConfig: ttsConfig ?? this.ttsConfig,
      hudLabel: clearHud ? null : (hudLabel ?? this.hudLabel),
      hardwareKeysSupported:
          hardwareKeysSupported ?? this.hardwareKeysSupported,
      hardwareAccelerationSupported:
          hardwareAccelerationSupported ?? this.hardwareAccelerationSupported,
    );
  }
}

class ReaderSessionController extends Notifier<ReaderSessionState> {
  ReaderSessionController(this.book);

  final Book book;
  late final ReaderEngine engine;
  late final ReaderTtsService ttsService;
  final controlsNotifier = ValueNotifier<bool>(false);
  final pageTurnController = PageTurnController();

  final _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<HardwareKeyAction>? _hardwareKeySub;
  Timer? _autoScrollTimer;
  Timer? _hudTimer;
  Timer? _saveLocatorTimer;
  ReaderLocator? _pendingSaveLocator;
  bool _modalOpen = false;
  ({int left, int top, int width, int height})? _viewportRectPx;
  bool _disposed = false;

  @override
  ReaderSessionState build() {
    engine = switch (book.format) {
      BookFormat.epub || BookFormat.cbz => ReadiumReaderAdapter(
          cssChannel: ref.read(readerCssChannelProvider),
        ),
      BookFormat.pdf => PdfrxReaderAdapter(),
    };
    if (engine case final ReflowableReaderAdapter reflowable) {
      reflowable.bindControlsNotifier(controlsNotifier);
    }
    controlsNotifier.addListener(_syncNativeEffectsConfig);

    ttsService = ReaderTtsService(
      engine: engine,
      audioHandler: ref.read(ttsAudioHandlerProvider),
      getLocator: () => state.currentLocator,
      getTypography: () => state.typography,
    );

    ref.onDispose(_disposeSession);
    unawaited(_initialize());
    return const ReaderSessionState();
  }

  Future<void> _initialize() async {
    final libRepo = ref.read(libraryRepositoryProvider);
    final readerRepo = ref.read(readerRepositoryProvider);
    final prefs = ref.read(readerPreferencesProvider);

    final lastLocator = await libRepo.getLastLocator(book.id);
    var profile = await readerRepo.getProfileForBook(book.id);
    profile = await _resolveCustomFontPath(profile);
    final keysSupported =
        await ref.read(hardwareKeysChannelProvider).isSupported();
    final hwAccelSupported = await ref
        .read(readerCssChannelProvider)
        .isHardwareAccelerationSupported();
    if (_disposed) return;

    await libRepo.markOpened(book.id);
    if (hwAccelSupported) {
      await ref
          .read(readerCssChannelProvider)
          .setHardwareAcceleration(enabled: prefs.hardwareAccelerationEnabled);
    }
    if (engine case final ReflowableReaderAdapter reflowable) {
      await reflowable.applyTypography(
        profile,
        theme: prefs.themeMode,
        eInkMode: prefs.eInkMode,
      );
    } else if (engine case final PdfReaderAdapter pdf) {
      await pdf.setColorInversion(enabled: prefs.pdfInvertColors);
      await pdf.setZoomLock(locked: prefs.pdfZoomLock);
    }

    _subs.add(
      engine.locatorStream.listen((locator) {
        if (_disposed) return;
        state = state.copyWith(currentLocator: locator);
        _pendingSaveLocator = locator;
        _saveLocatorTimer?.cancel();
        _saveLocatorTimer = Timer(const Duration(milliseconds: 350), () {
          final pending = _pendingSaveLocator;
          _pendingSaveLocator = null;
          if (!_disposed && pending != null) {
            unawaited(libRepo.saveLocator(book.id, pending));
          }
        });
      }),
    );

    _subs.add(
      readerRepo.watchBookmarks(book.id).listen((items) {
        if (_disposed) return;
        state = state.copyWith(bookmarks: items);
      }),
    );

    _subs.add(
      readerRepo.watchHighlights(book.id).listen((items) {
        if (_disposed) return;
        state = state.copyWith(highlights: items);
        unawaited(engine.syncHighlights(items));
      }),
    );

    _subs.add(
      engine.highlightRequests.listen((req) {
        if (_disposed) return;
        unawaited(_createHighlightFromSelection(req.locator, req.actionId));
      }),
    );

    _subs.add(
      engine.annotationTaps.listen((id) {
        if (_disposed) return;
        final match =
            state.highlights.where((h) => h.id == id).firstOrNull;
        if (match != null) {
          state = state.copyWith(editingAnnotation: match);
        }
      }),
    );

    _subs.add(
      ttsService.stateStream.listen((tts) {
        if (_disposed) return;
        state = state.copyWith(ttsState: tts);
      }),
    );

    await _syncVolumeKeyBinding(prefs.volumeKeysTurnPages && keysSupported);
    await engine.open(book, initialLocator: lastLocator);
    if (_disposed) return;

    if (engine case final ReflowableReaderAdapter reflowable) {
      Future<void>.delayed(const Duration(milliseconds: 450), () {
        if (!_disposed) {
          unawaited(
            reflowable.applyTypography(
              state.typography,
              theme: ref.read(readerPreferencesProvider).themeMode,
              eInkMode: ref.read(readerPreferencesProvider).eInkMode,
            ),
          );
          unawaited(engine.syncHighlights(state.highlights));
        }
      });
    }

    final toc = await engine.tableOfContents();
    if (_disposed) return;

    state = state.copyWith(
      isReady: true,
      currentLocator: lastLocator,
      typography: profile,
      toc: toc,
      hardwareKeysSupported: keysSupported,
      hardwareAccelerationSupported: hwAccelSupported,
    );
    _syncNativeEffectsConfig();
  }

  void setModalOpen(bool open) {
    if (_modalOpen == open) return;
    _modalOpen = open;
    _syncNativeEffectsConfig();
  }

  void setViewportRectPx(int left, int top, int width, int height) {
    final next = (left: left, top: top, width: width, height: height);
    if (_viewportRectPx == next) return;
    _viewportRectPx = next;
    _syncNativeEffectsConfig();
  }

  void _syncNativeEffectsConfig() {
    if (_disposed) return;
    final prefs = ref.read(readerPreferencesProvider);
    final isReflowable = book.format != BookFormat.pdf;
    final isDarkPaper = prefs.themeMode == ReaderThemeMode.night;
    final paperArgb = switch (prefs.themeMode) {
      ReaderThemeMode.paper => 0xFFFCF9F4,
      ReaderThemeMode.sepia => 0xFFF6ECD9,
      ReaderThemeMode.night => 0xFF171614,
    };
    final warmColor = prefs.warmFilterEnabled
        ? (((prefs.warmFilterOpacity * 255).round().clamp(0, 255) << 24) |
            (prefs.warmFilterColorArgb & 0x00FFFFFF))
        : 0;
    final vp = _viewportRectPx;

    unawaited(
      ref.read(readerCssChannelProvider).setReaderEffectsConfig(
            active: isReflowable && state.isReady,
            effect: prefs.pageTurnAnimation.name,
            paperColor: paperArgb,
            isDark: isDarkPaper,
            eInk: prefs.eInkMode,
            scrollMode: state.typography.scrollMode,
            chromeVisible: controlsNotifier.value,
            modalOpen: _modalOpen,
            hwAccel: prefs.hardwareAccelerationEnabled,
            warmOverlayColor: warmColor,
            dimAlpha: prefs.screenDimOpacity,
            leftPx: vp?.left ?? 0,
            topPx: vp?.top ?? 0,
            widthPx: vp?.width ?? 0,
            heightPx: vp?.height ?? 0,
          ),
    );
  }

  Future<void> _createHighlightFromSelection(
    ReaderLocator locator,
    String actionId,
  ) async {
    final saved = await ref
        .read(readerRepositoryProvider)
        .saveHighlight(book.id, locator);
    if (_disposed) return;
    if (actionId == 'note') {
      state = state.copyWith(editingAnnotation: saved);
    } else {
      _showHud('Highlight Saved');
    }
  }

  Future<void> savePdfSelectionHighlight({required bool withNote}) async {
    if (engine case final PdfReaderAdapter pdf) {
      final quote = pdf.selectedText.value?.trim();
      if (quote == null || quote.isEmpty) return;
      final page = pdf.currentPage;
      final total = pdf.pageCount;
      final loc = ReaderLocator(
        href: book.filePath,
        mediaType: 'application/pdf',
        title: 'Page $page',
        position: page,
        totalProgression: total > 0 ? page / total : 0.0,
        highlightText: quote,
        updatedAt: DateTime.now().toUtc(),
      );
      await pdf.clearSelection();
      await _createHighlightFromSelection(loc, withNote ? 'note' : 'highlight');
    }
  }

  void openAnnotationEditor(ReaderAnnotation annotation) {
    state = state.copyWith(editingAnnotation: annotation);
  }

  void clearAnnotationEditor() {
    state = state.copyWith(clearEditingAnnotation: true);
  }

  Future<void> updateHighlight(
    String id, {
    String? note,
    int? colorArgb,
  }) async {
    await ref
        .read(readerRepositoryProvider)
        .updateAnnotation(id, note: note, colorArgb: colorArgb);
    state = state.copyWith(clearEditingAnnotation: true);
    _showHud('Highlight Updated');
  }

  Future<void> deleteAnnotation(String id) async {
    await ref.read(readerRepositoryProvider).deleteAnnotation(id);
    if (state.editingAnnotation?.id == id) {
      state = state.copyWith(clearEditingAnnotation: true);
    }
  }

  Future<void> _syncVolumeKeyBinding(bool enabled) async {
    final keys = ref.read(hardwareKeysChannelProvider);
    await keys.setVolumeKeyInterception(enabled: enabled);
    if (enabled && _hardwareKeySub == null) {
      _hardwareKeySub = keys.keyEvents.listen((action) {
        switch (action) {
          case HardwareKeyAction.volumeUp:
            unawaited(goBackward());
          case HardwareKeyAction.volumeDown:
            unawaited(goForward());
        }
      });
    } else if (!enabled && _hardwareKeySub != null) {
      await _hardwareKeySub?.cancel();
      _hardwareKeySub = null;
    }
  }

  Future<void> updateTypography(TypographyProfile next) async {
    final resolved = await _resolveCustomFontPath(next);
    state = state.copyWith(typography: resolved);
    await ref
        .read(readerRepositoryProvider)
        .saveProfile(resolved, attachToBookId: book.id);
    final prefs = ref.read(readerPreferencesProvider);
    if (engine case final ReflowableReaderAdapter reflowable) {
      await reflowable.applyTypography(
        resolved,
        theme: prefs.themeMode,
        eInkMode: prefs.eInkMode,
      );
    }
    _syncNativeEffectsConfig();
  }

  Future<TypographyProfile> _resolveCustomFontPath(
    TypographyProfile profile,
  ) async {
    if (profile.fontFamily == 'System' ||
        profile.fontFamily == 'serif' ||
        profile.fontFamily == 'sans-serif') {
      return profile.customFontPath == null
          ? profile
          : profile.copyWith(clearCustomFontPath: true);
    }

    final customFiles = await ref.read(fileVaultProvider).listCustomFonts();
    final match = customFiles
        .where(
          (f) =>
              p.basenameWithoutExtension(f.path).toLowerCase() ==
              profile.fontFamily.toLowerCase(),
        )
        .firstOrNull;
    return match != null
        ? profile.copyWith(customFontPath: match.path)
        : profile.copyWith(clearCustomFontPath: true);
  }

  Future<void> updatePreferences(ReaderPreferences next) async {
    await ref.read(readerPreferencesProvider.notifier).update(next);
    if (engine case final ReflowableReaderAdapter reflowable) {
      await reflowable.applyTypography(
        state.typography,
        theme: next.themeMode,
        eInkMode: next.eInkMode,
      );
    } else if (engine case final PdfReaderAdapter pdf) {
      await pdf.setColorInversion(enabled: next.pdfInvertColors);
      await pdf.setZoomLock(locked: next.pdfZoomLock);
    }
    if (state.hardwareKeysSupported) {
      await _syncVolumeKeyBinding(next.volumeKeysTurnPages);
    }
    if (state.hardwareAccelerationSupported) {
      await ref
          .read(readerCssChannelProvider)
          .setHardwareAcceleration(enabled: next.hardwareAccelerationEnabled);
    }
    if (state.autoScrollActive) {
      _restartAutoScrollTimer(next.autoScrollSpeedPxPerSec);
    }
    _syncNativeEffectsConfig();
  }

  Future<void> toggleBookmark() async {
    final loc = state.currentLocator ??
        ReaderLocator(
          href: book.filePath,
          mediaType: 'application/octet-stream',
          title: book.title,
          updatedAt: DateTime.now().toUtc(),
        );
    final added =
        await ref.read(readerRepositoryProvider).toggleBookmark(book.id, loc);
    _showHud(added ? 'Bookmark Saved' : 'Bookmark Removed');
  }

  Future<void> toggleTts() async {
    switch (state.ttsState) {
      case TtsPlaybackState.idle || TtsPlaybackState.error:
        await ttsService.startReading(bookTitle: book.title);
      case TtsPlaybackState.playing || TtsPlaybackState.loading:
        await ttsService.pause();
      case TtsPlaybackState.paused:
        await ttsService.resume();
    }
  }

  Future<void> stopTts() => ttsService.stop();
  Future<void> nextTts() => ttsService.next();
  Future<void> previousTts() => ttsService.previous();

  Future<void> updateTtsConfig(TtsConfig next) async {
    state = state.copyWith(ttsConfig: next);
    await ttsService.updateConfig(next);
  }

  Future<List<TtsVoiceOption>> availableTtsVoices() =>
      ttsService.availableVoices();

  Future<void> goForward() async {
    if (engine is PdfReaderAdapter) {
      await pageTurnController.trigger(
        PageTurnDirection.forward,
        captureSnapshot: true,
      );
      await engine.goForward();
      return;
    }
    if (!state.typography.scrollMode) {
      final handled = await ref
          .read(readerCssChannelProvider)
          .turnPage(forward: true);
      if (handled) return;
    }
    await engine.goForward();
  }

  Future<void> goBackward() async {
    if (engine is PdfReaderAdapter) {
      await pageTurnController.trigger(
        PageTurnDirection.backward,
        captureSnapshot: true,
      );
      await engine.goBackward();
      return;
    }
    if (!state.typography.scrollMode) {
      final handled = await ref
          .read(readerCssChannelProvider)
          .turnPage(forward: false);
      if (handled) return;
    }
    await engine.goBackward();
  }

  Future<void> goToHref(String href) => engine.goToHref(href);

  Future<void> goToLocator(ReaderLocator locator) => engine.goToLocator(locator);

  Future<void> goToProgression(double progression) =>
      engine.goToProgression(progression);

  Future<List<ReaderSearchResult>> search(String query) => engine.search(query);

  void toggleAutoScroll() {
    final next = !state.autoScrollActive;
    state = state.copyWith(autoScrollActive: next);
    if (next) {
      var speed = ref.read(readerPreferencesProvider).autoScrollSpeedPxPerSec;
      if (speed <= 0) {
        speed = 24.0;
        unawaited(
          updatePreferences(
            ref.read(readerPreferencesProvider).copyWith(
                  autoScrollSpeedPxPerSec: speed,
                ),
          ),
        );
      }
      _restartAutoScrollTimer(speed);
      _showHud('Auto-Advance Active');
    } else {
      _autoScrollTimer?.cancel();
      _autoScrollTimer = null;
      _showHud('Auto-Advance Paused');
    }
  }

  void _restartAutoScrollTimer(double speedPxPerSec) {
    _autoScrollTimer?.cancel();
    if (speedPxPerSec <= 0) return;
    final seconds = (20.0 - (speedPxPerSec / 5.0)).clamp(3.0, 18.0);
    _autoScrollTimer = Timer.periodic(
      Duration(milliseconds: (seconds * 1000).round()),
      (_) => unawaited(goForward()),
    );
  }

  void handleEdgeGesture(EdgeGestureAction action, double verticalDelta) {
    if (action == EdgeGestureAction.none) return;
    final prefs = ref.read(readerPreferencesProvider);
    final step = -verticalDelta / 360.0;

    switch (action) {
      case EdgeGestureAction.screenDimmer:
        final next = (prefs.screenDimOpacity + step).clamp(0.0, 0.72);
        unawaited(updatePreferences(prefs.copyWith(screenDimOpacity: next)));
        _showHud('Dimmer ${(next * 100).round()}%');
      case EdgeGestureAction.warmFilterIntensity:
        final next = (prefs.warmFilterOpacity + step).clamp(0.0, 0.60);
        unawaited(
          updatePreferences(
            prefs.copyWith(
              warmFilterEnabled: next > 0.02,
              warmFilterOpacity: next,
            ),
          ),
        );
        _showHud('Warmth ${(next * 100).round()}%');
      case EdgeGestureAction.fontSize:
        final nextPt =
            (state.typography.fontSizePt + step * 14).clamp(11.0, 38.0);
        unawaited(
          updateTypography(state.typography.copyWith(fontSizePt: nextPt)),
        );
        _showHud('Type ${nextPt.toStringAsFixed(0)} pt');
      case EdgeGestureAction.none:
        break;
    }
  }

  void executeTapZone(TapZoneAction action) {
    switch (action) {
      case TapZoneAction.nextPage:
        unawaited(goForward());
      case TapZoneAction.previousPage:
        unawaited(goBackward());
      case TapZoneAction.toggleChrome:
        controlsNotifier.value = !controlsNotifier.value;
      case TapZoneAction.toggleBookmark:
        unawaited(toggleBookmark());
      case TapZoneAction.toggleTts:
        unawaited(toggleTts());
      case TapZoneAction.none:
        break;
    }
  }

  void _showHud(String label) {
    _hudTimer?.cancel();
    state = state.copyWith(hudLabel: label);
    _hudTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!_disposed) state = state.copyWith(clearHud: true);
    });
  }

  void _disposeSession() {
    _disposed = true;
    _autoScrollTimer?.cancel();
    _hudTimer?.cancel();
    _saveLocatorTimer?.cancel();
    final pendingSave = _pendingSaveLocator;
    _pendingSaveLocator = null;
    if (pendingSave != null) {
      unawaited(ref.read(libraryRepositoryProvider).saveLocator(book.id, pendingSave));
    }
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    unawaited(_hardwareKeySub?.cancel());
    controlsNotifier.removeListener(_syncNativeEffectsConfig);
    controlsNotifier.dispose();
    unawaited(ttsService.dispose());
    unawaited(
      ref.read(readerCssChannelProvider).setReaderEffectsConfig(
            active: false,
            effect: 'none',
            paperColor: 0xFFFCF9F4,
            isDark: false,
            eInk: false,
            scrollMode: false,
            chromeVisible: false,
            modalOpen: false,
            hwAccel: true,
          ),
    );
    unawaited(
      ref
          .read(hardwareKeysChannelProvider)
          .setVolumeKeyInterception(enabled: false),
    );
    unawaited(engine.dispose());
  }
}

final readerSessionProvider = NotifierProvider.autoDispose
    .family<ReaderSessionController, ReaderSessionState, Book>(
  ReaderSessionController.new,
);
