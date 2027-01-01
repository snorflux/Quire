import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/sun_reader_theme.dart';
import '../../library/domain/book.dart';
import '../domain/annotation.dart';
import '../domain/locator.dart';
import '../domain/reader_engine.dart';
import '../domain/reader_preferences.dart';
import '../domain/tts_controller.dart';
import '../domain/typography_profile.dart';
import 'reader_controller.dart';
import 'widgets/advanced_reader_drawer.dart';
import 'widgets/highlight_editor_sheet.dart';
import 'widgets/page_turn_overlay.dart';
import 'widgets/toc_search_sheet.dart';
import 'widgets/tts_controls.dart';
import 'widgets/typography_sheet.dart';

/// Quiet Printed Book reader shell: zero-chrome reading canvas with subtle
/// running headers/footers, optional paper grain, binding gutter in 2-page
/// landscape, and translucent frosted-paper floating HUD pills on center tap.
class ReaderShellScreen extends ConsumerStatefulWidget {
  const ReaderShellScreen({super.key, required this.book});

  final Book book;

  @override
  ConsumerState<ReaderShellScreen> createState() => _ReaderShellScreenState();
}

class _ReaderShellScreenState extends ConsumerState<ReaderShellScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _readerViewportKey = GlobalKey();
  double? _scrubValue;
  String? _openedEditorId;
  bool? _lastImmersiveVisible;

  void _reportViewportRect(ReaderSessionController controller) {
    final ctx = _readerViewportKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final dpr = MediaQuery.devicePixelRatioOf(ctx);
    final topLeft = box.localToGlobal(Offset.zero);
    controller.setViewportRectPx(
      (topLeft.dx * dpr).round(),
      (topLeft.dy * dpr).round(),
      (box.size.width * dpr).round(),
      (box.size.height * dpr).round(),
    );
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  void _syncSystemChrome(bool controlsVisible) {
    if (_lastImmersiveVisible == controlsVisible) return;
    _lastImmersiveVisible = controlsVisible;
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        controlsVisible ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(readerSessionProvider(widget.book));
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    final prefs = ref.watch(readerPreferencesProvider);
    final palette = context.sunPalette;

    ref.listen<ReaderAnnotation?>(
      readerSessionProvider(widget.book).select((s) => s.editingAnnotation),
      (_, next) {
        if (next != null && next.id != _openedEditorId) {
          _openedEditorId = next.id;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showHighlightEditor(context, next);
          });
        } else if (next == null) {
          _openedEditorId = null;
        }
      },
    );

    final progression =
        (_scrubValue ?? session.currentLocator?.totalProgression ?? 0.0)
            .clamp(0.0, 1.0);
    final percent = (progression * 100).round();
    final chapterTitle = resolveChapterTitle(
      session.currentLocator,
      session.toc,
      bookTitle: widget.book.title,
    );
    final locationLabel = session.currentLocator?.position != null
        ? 'Page ${session.currentLocator!.position} · $percent%'
        : (chapterTitle != null ? '$chapterTitle · $percent%' : '$percent%');
    final runningFooterLabel = session.currentLocator?.position != null
        ? 'Page ${session.currentLocator!.position}  ·  $percent%'
        : '$percent%';

    final paper = _paperColors(prefs);
    final isDarkPaper = paper.brightness == Brightness.dark;
    final ttsActive = session.ttsState != TtsPlaybackState.idle;
    final size = MediaQuery.sizeOf(context);
    final showBindingGutter = size.width > size.height &&
        size.width >= 600 &&
        !session.typography.scrollMode &&
        !prefs.eInkMode;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reportViewportRect(controller);
    });

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDarkPaper
          ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
          : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: paper.bg,
        onEndDrawerChanged: (open) => controller.setModalOpen(open),
        endDrawer: AdvancedReaderDrawer(book: widget.book),
        body: Stack(
          children: [
            // Generously framed reading surface with optional 3D page-turn curl
            Positioned.fill(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 24, 4, 20),
                  child: SizedBox.expand(
                    key: _readerViewportKey,
                    child: session.isReady
                        ? PageTurnOverlay(
                            controller: controller.pageTurnController,
                            animation: prefs.pageTurnAnimation,
                            eInkMode: prefs.eInkMode,
                            hardwareAccelerationEnabled:
                                prefs.hardwareAccelerationEnabled,
                            paperColor: paper.bg,
                            isDarkPaper: isDarkPaper,
                            child: _buildInteractiveSurface(
                              context,
                              controller,
                              prefs,
                            ),
                          )
                        : Center(
                            child: CircularProgressIndicator(
                              color: palette.accent,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            // Optional ultra-subtle paper grain overlay (~2.5% opacity)
            if (prefs.paperGrainEnabled && !prefs.eInkMode)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _PaperGrainPainter(isDark: isDarkPaper),
                    ),
                  ),
                ),
              ),
            // Soft center-gutter binding shadow in two-page landscape mode
            if (showBindingGutter)
              Center(
                child: IgnorePointer(
                  child: Container(
                    width: 28,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: isDarkPaper ? 0.24 : 0.06),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            // Left & right vertical edge-slide gesture strips
            Positioned(
              left: 0,
              top: 96,
              bottom: 96,
              width: 22,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: (d) =>
                    controller.handleEdgeGesture(prefs.leftEdgeAction, d.delta.dy),
              ),
            ),
            Positioned(
              right: 0,
              top: 96,
              bottom: 96,
              width: 22,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: (d) =>
                    controller.handleEdgeGesture(prefs.rightEdgeAction, d.delta.dy),
              ),
            ),
            if (prefs.warmFilterEnabled)
              IgnorePointer(
                child: ColoredBox(
                  color: Color(prefs.warmFilterColorArgb)
                      .withValues(alpha: prefs.warmFilterOpacity),
                  child: const SizedBox.expand(),
                ),
              ),
            if (prefs.screenDimOpacity > 0.01)
              IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: prefs.screenDimOpacity),
                  child: const SizedBox.expand(),
                ),
              ),
            // PDF floating highlight selection pill
            if (controller.engine case final PdfReaderAdapter pdf)
              ValueListenableBuilder<String?>(
                valueListenable: pdf.selectedText,
                builder: (context, selected, _) {
                  if (selected == null || selected.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Positioned(
                    bottom: ttsActive ? 176 : 124,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _FrostedPill(
                        palette: palette,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () => controller
                                  .savePdfSelectionHighlight(withNote: false),
                              child: Text(
                                'Highlight',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => controller
                                  .savePdfSelectionHighlight(withNote: true),
                              child: Text(
                                'Add note',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            // Running Header/Footer + Detached Floating HUD Pills
            ValueListenableBuilder<bool>(
              valueListenable: controller.controlsNotifier,
              builder: (context, visible, _) {
                _syncSystemChrome(visible);
                final dur = palette.isEInk
                    ? Duration.zero
                    : const Duration(milliseconds: 220);

                return Stack(
                  children: [
                    // Subtle running header & footer when HUD is hidden
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: visible ? 0.0 : 1.0,
                          duration: dur,
                          child: SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 4, 24, 6),
                              child: Column(
                                children: [
                                  Text(
                                    chapterTitle ?? widget.book.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      fontSize: 11.5,
                                      color: paper.ink.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    runningFooterLabel,
                                    maxLines: 1,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: paper.ink.withValues(alpha: 0.45),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Top floating frosted-paper pill
                    Positioned(
                      top: 0,
                      left: 14,
                      right: 14,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: IgnorePointer(
                            ignoring: !visible,
                            child: AnimatedOpacity(
                              opacity: visible ? 1.0 : 0.0,
                              duration: dur,
                              curve: Curves.easeOutCubic,
                              child: AnimatedSlide(
                                offset: visible
                                    ? Offset.zero
                                    : const Offset(0, -0.18),
                                duration: dur,
                                curve: Curves.easeOutCubic,
                                child: _TopHudPill(
                                  bookTitle: widget.book.title,
                                  chapterTitle: chapterTitle,
                                  isBookmarked: session.isBookmarkedAtCurrent,
                                  onBack: () => Navigator.of(context).pop(),
                                  onToggleBookmark: controller.toggleBookmark,
                                  onOpenToc: () => _showTocSheet(context),
                                  onOpenAdvanced: () =>
                                      _scaffoldKey.currentState?.openEndDrawer(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Floating TTS mini-player pill
                    if (ttsActive)
                      Positioned(
                        left: 14,
                        right: 14,
                        bottom: visible ? 132 : 26,
                        child: SafeArea(
                          top: false,
                          child: TtsMiniPlayer(
                            ttsState: session.ttsState,
                            config: session.ttsConfig,
                            usesMediaOverlays:
                                controller.ttsService.usesMediaOverlays,
                            onTogglePlayPause: controller.toggleTts,
                            onPrevious: controller.previousTts,
                            onNext: controller.nextTts,
                            onStop: controller.stopTts,
                            onCycleRate: () {
                              const rates = [0.85, 1.0, 1.25, 1.5, 1.75];
                              final nextIdx = (rates.indexWhere(
                                        (r) =>
                                            (r - session.ttsConfig.rate).abs() <
                                            0.05,
                                      ) +
                                      1) %
                                  rates.length;
                              controller.updateTtsConfig(
                                session.ttsConfig.copyWith(rate: rates[nextIdx]),
                              );
                            },
                            onOpenSettings: () => _showTtsSettings(context),
                          ),
                        ),
                      ),
                    // Bottom floating frosted-paper pill
                    Positioned(
                      bottom: 0,
                      left: 14,
                      right: 14,
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: IgnorePointer(
                            ignoring: !visible,
                            child: AnimatedOpacity(
                              opacity: visible ? 1.0 : 0.0,
                              duration: dur,
                              curve: Curves.easeOutCubic,
                              child: AnimatedSlide(
                                offset: visible
                                    ? Offset.zero
                                    : const Offset(0, 0.18),
                                duration: dur,
                                curve: Curves.easeOutCubic,
                                child: _BottomHudPill(
                                  locationLabel: locationLabel,
                                  progression: progression,
                                  autoScrollActive: session.autoScrollActive,
                                  ttsActive: ttsActive,
                                  isEInk: prefs.eInkMode,
                                  onScrubChanged: (v) =>
                                      setState(() => _scrubValue = v),
                                  onScrubEnd: (v) {
                                    setState(() => _scrubValue = null);
                                    controller.goToProgression(v);
                                  },
                                  onOpenTypography: () =>
                                      _showTypographySheet(context),
                                  onToggleTts: controller.toggleTts,
                                  onToggleAutoScroll:
                                      controller.toggleAutoScroll,
                                  onToggleEInk: () =>
                                      controller.updatePreferences(
                                    prefs.copyWith(eInkMode: !prefs.eInkMode),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            if (session.hudLabel != null)
              Center(
                child: IgnorePointer(
                  child: _FrostedPill(
                    palette: palette,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    child: Text(
                      session.hudLabel!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveSurface(
    BuildContext context,
    ReaderSessionController controller,
    ReaderPreferences prefs,
  ) {
    final view = controller.engine.buildReaderView(context);
    if (widget.book.format != BookFormat.pdf) return view;

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) {
            final col = ((details.localPosition.dx / constraints.maxWidth) * 3)
                .floor()
                .clamp(0, 2);
            final row = ((details.localPosition.dy / constraints.maxHeight) * 3)
                .floor()
                .clamp(0, 2);
            controller.executeTapZone(prefs.tapZoneGrid[row * 3 + col]);
          },
          child: view,
        );
      },
    );
  }

  ({Color bg, Color ink, Brightness brightness}) _paperColors(
    ReaderPreferences prefs,
  ) {
    if (prefs.eInkMode) {
      return prefs.themeMode == ReaderThemeMode.night
          ? (bg: Colors.black, ink: Colors.white, brightness: Brightness.dark)
          : (bg: Colors.white, ink: Colors.black, brightness: Brightness.light);
    }
    return switch (prefs.themeMode) {
      ReaderThemeMode.paper => (
          bg: const Color(0xFFFCF9F4),
          ink: const Color(0xFF211D19),
          brightness: Brightness.light,
        ),
      ReaderThemeMode.sepia => (
          bg: const Color(0xFFF6ECD9),
          ink: const Color(0xFF2B2116),
          brightness: Brightness.light,
        ),
      ReaderThemeMode.night => (
          bg: const Color(0xFF171614),
          ink: const Color(0xFFD1CCC4),
          brightness: Brightness.dark,
        ),
    };
  }

  void _showTypographySheet(BuildContext context) async {
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    controller.setModalOpen(true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TypographySheet(
        book: widget.book,
        onOpenAdvanced: () => _scaffoldKey.currentState?.openEndDrawer(),
      ),
    );
    if (mounted) controller.setModalOpen(false);
  }

  void _showTocSheet(BuildContext context) async {
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    controller.setModalOpen(true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TocSearchSheet(book: widget.book),
    );
    if (mounted) controller.setModalOpen(false);
  }

  void _showTtsSettings(BuildContext context) async {
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    controller.setModalOpen(true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TtsVoiceSheet(book: widget.book),
    );
    if (mounted) controller.setModalOpen(false);
  }

  Future<void> _showHighlightEditor(
    BuildContext context,
    ReaderAnnotation annotation,
  ) async {
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    controller.setModalOpen(true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => HighlightEditorSheet(
        annotation: annotation,
        onSave: (note, colorArgb) {
          Navigator.of(sheetCtx).pop();
          controller.updateHighlight(
            annotation.id,
            note: note,
            colorArgb: colorArgb,
          );
        },
        onDelete: () {
          Navigator.of(sheetCtx).pop();
          controller.deleteAnnotation(annotation.id);
        },
      ),
    );
    controller.setModalOpen(false);
    controller.clearAnnotationEditor();
  }
}

/// Resolves the current chapter title from [locator] or by matching its href
/// against [toc]. Returns null if none is found or if it matches [bookTitle].
String? resolveChapterTitle(
  ReaderLocator? locator,
  List<TocEntry> toc, {
  String? bookTitle,
}) {
  if (locator == null) return null;
  String? candidate = locator.title?.trim();
  if (candidate == null || candidate.isEmpty) {
    final href = locator.href.trim();
    if (href.isNotEmpty) {
      candidate =
          _findTocTitle(toc, href, exactOnly: true) ??
          _findTocTitle(toc, href.split('#').first, exactOnly: false);
    }
  }
  if (candidate == null || candidate.isEmpty) return null;
  if (bookTitle != null && candidate == bookTitle.trim()) return null;
  return candidate;
}

String? _findTocTitle(
  List<TocEntry> entries,
  String target, {
  required bool exactOnly,
}) {
  for (final entry in entries) {
    final entryHref = entry.href.trim();
    final candidateHref = exactOnly ? entryHref : entryHref.split('#').first;
    final title = entry.title.trim();
    if (title.isNotEmpty && candidateHref == target) {
      return title;
    }
    final nested = _findTocTitle(entry.children, target, exactOnly: exactOnly);
    if (nested != null) return nested;
  }
  return null;
}

class _FrostedPill extends StatelessWidget {
  const _FrostedPill({
    required this.palette,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final SunPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(palette.isEInk ? 4 : 24);
    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.isEInk
            ? palette.surfacePaperWhite
            : palette.surfacePaperWhite.withValues(alpha: 0.88),
        borderRadius: radius,
        border: Border.all(
          color: palette.isEInk
              ? palette.ink
              : palette.divider.withValues(alpha: 0.9),
          width: palette.isEInk ? 1.5 : 1,
        ),
        boxShadow: palette.isEInk
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF211D19).withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );

    if (palette.isEInk) return inner;
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: inner,
      ),
    );
  }
}

class _TopHudPill extends StatelessWidget {
  const _TopHudPill({
    required this.bookTitle,
    required this.isBookmarked,
    required this.onBack,
    required this.onToggleBookmark,
    required this.onOpenToc,
    required this.onOpenAdvanced,
    this.chapterTitle,
  });

  final String bookTitle;
  final String? chapterTitle;
  final bool isBookmarked;
  final VoidCallback onBack;
  final VoidCallback onToggleBookmark;
  final VoidCallback onOpenToc;
  final VoidCallback onOpenAdvanced;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final hasChapter = chapterTitle != null && chapterTitle!.isNotEmpty;

    return _FrostedPill(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to library',
            icon: Icon(Icons.arrow_back_rounded, color: palette.ink),
            onPressed: onBack,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasChapter ? chapterTitle! : bookTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: hasChapter ? 15 : 16,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                if (hasChapter)
                  Text(
                    bookTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: palette.inkMuted),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Bookmark',
            icon: Icon(
              isBookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: isBookmarked ? palette.accent : palette.ink,
            ),
            onPressed: onToggleBookmark,
          ),
          IconButton(
            tooltip: 'Contents, Highlights & Search',
            icon: Icon(Icons.menu_book_outlined, color: palette.ink),
            onPressed: onOpenToc,
          ),
          IconButton(
            tooltip: 'Reader Overrides',
            icon: Icon(Icons.tune_rounded, color: palette.ink),
            onPressed: onOpenAdvanced,
          ),
        ],
      ),
    );
  }
}

class _BottomHudPill extends StatelessWidget {
  const _BottomHudPill({
    required this.locationLabel,
    required this.progression,
    required this.autoScrollActive,
    required this.ttsActive,
    required this.isEInk,
    required this.onScrubChanged,
    required this.onScrubEnd,
    required this.onOpenTypography,
    required this.onToggleTts,
    required this.onToggleAutoScroll,
    required this.onToggleEInk,
  });

  final String locationLabel;
  final double progression;
  final bool autoScrollActive;
  final bool ttsActive;
  final bool isEInk;
  final ValueChanged<double> onScrubChanged;
  final ValueChanged<double> onScrubEnd;
  final VoidCallback onOpenTypography;
  final VoidCallback onToggleTts;
  final VoidCallback onToggleAutoScroll;
  final VoidCallback onToggleEInk;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;

    return _FrostedPill(
      palette: palette,
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  locationLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: palette.inkMuted,
                  ),
                ),
              ),
              SunPillButton(
                label: 'Aa',
                style: SunPillStyle.secondary,
                compact: true,
                onTap: onOpenTypography,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: progression.clamp(0.0, 1.0),
              onChanged: onScrubChanged,
              onChangeEnd: onScrubEnd,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _HudAction(
                icon: Icons.headphones_outlined,
                label: 'Listen',
                active: ttsActive,
                onTap: onToggleTts,
              ),
              _HudAction(
                icon: autoScrollActive
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
                label: autoScrollActive ? 'Pause' : 'Auto',
                active: autoScrollActive,
                onTap: onToggleAutoScroll,
              ),
              _HudAction(
                icon: Icons.contrast_rounded,
                label: 'E-Ink',
                active: isEInk,
                onTap: onToggleEInk,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HudAction extends StatelessWidget {
  const _HudAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? palette.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(palette.isEInk ? 4 : 999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? palette.accentInk : palette.inkMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? palette.accentInk : palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(42);
    final speckPaint = Paint()
      ..color = (isDark ? Colors.white : const Color(0xFF211D19))
          .withValues(alpha: 0.025);
    const count = 900;
    for (var i = 0; i < count; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final r = 0.5 + rnd.nextDouble() * 0.7;
      canvas.drawCircle(Offset(x, y), r, speckPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
