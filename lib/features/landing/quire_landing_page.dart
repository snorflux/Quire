import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/sun_palette.dart';
import 'landing_launcher.dart';

enum LandingRoute {
  home('/'),
  privacy('/privacy'),
  terms('/terms');

  const LandingRoute(this.path);
  final String path;

  static LandingRoute fromPath(String raw) {
    final normalized = raw.trim().toLowerCase().replaceFirst(RegExp(r'/+$'), '');
    if (normalized == '/privacy' || normalized == '/privacy-policy') {
      return LandingRoute.privacy;
    }
    if (normalized == '/terms' ||
        normalized == '/terms-and-conditions' ||
        normalized == '/tos') {
      return LandingRoute.terms;
    }
    return LandingRoute.home;
  }
}

enum LandingThemePreset {
  paper('Paper', SunPalette.paper),
  sepia('Sepia', SunPalette.sepia),
  night('Night', SunPalette.night),
  eInk('E-Ink', SunPalette.eInkLight);

  const LandingThemePreset(this.label, this.palette);
  final String label;
  final SunPalette palette;
}

class QuireLandingApp extends StatefulWidget {
  const QuireLandingApp({super.key, this.initialRoute});

  final LandingRoute? initialRoute;

  @override
  State<QuireLandingApp> createState() => _QuireLandingAppState();
}

class _QuireLandingAppState extends State<QuireLandingApp> {
  LandingThemePreset _preset = LandingThemePreset.paper;
  late LandingRoute _route;

  @override
  void initState() {
    super.initState();
    _route =
        widget.initialRoute ?? LandingRoute.fromPath(currentBrowserPath());
    listenBrowserPopState(() {
      if (!mounted) return;
      final next = LandingRoute.fromPath(currentBrowserPath());
      if (next != _route) setState(() => _route = next);
    });
  }

  void _navigate(LandingRoute next) {
    if (_route == next) return;
    pushBrowserPath(next.path);
    setState(() => _route = next);
  }

  @override
  Widget build(BuildContext context) {
    final palette = _preset.palette;
    final title = switch (_route) {
      LandingRoute.home => 'Quire — A Quiet Printed Book Reader',
      LandingRoute.privacy => 'Privacy Policy — Quire',
      LandingRoute.terms => 'Terms & Conditions — Quire',
    };
    return MaterialApp(
      title: title,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: palette.brightness,
        scaffoldBackgroundColor: palette.canvasWarm,
        fontFamily: 'Inter',
        extensions: [palette],
        colorScheme: ColorScheme(
          brightness: palette.brightness,
          primary: palette.accent,
          onPrimary: palette.accentInk,
          secondary: palette.ink,
          onSecondary: palette.canvasWarm,
          error: palette.accent,
          onError: palette.accentInk,
          surface: palette.surfacePaperWhite,
          onSurface: palette.ink,
        ),
      ),
      home: QuireLandingPage(
        preset: _preset,
        route: _route,
        onPresetChanged: (next) => setState(() => _preset = next),
        onRouteChanged: _navigate,
      ),
    );
  }
}

class QuireLandingPage extends StatefulWidget {
  const QuireLandingPage({
    super.key,
    required this.preset,
    required this.onPresetChanged,
    this.route = LandingRoute.home,
    this.onRouteChanged,
  });

  final LandingThemePreset preset;
  final LandingRoute route;
  final ValueChanged<LandingThemePreset> onPresetChanged;
  final ValueChanged<LandingRoute>? onRouteChanged;

  static const _githubUrl = 'https://github.com/snorflux/Quire';
  static const _releasesUrl = 'https://github.com/snorflux/Quire/releases/latest';
  static const _readmeUrl = 'https://github.com/snorflux/Quire#readme';

  @override
  State<QuireLandingPage> createState() => _QuireLandingPageState();
}

class _QuireLandingPageState extends State<QuireLandingPage> {
  final _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant QuireLandingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route != widget.route && _scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.preset.palette;
    final animDuration =
        palette.isEInk ? Duration.zero : const Duration(milliseconds: 220);

    return Scaffold(
      backgroundColor: palette.canvasWarm,
      body: Stack(
        children: [
          if (!palette.isEInk)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _PaperGrainPainter(
                    color: palette.ink.withValues(
                      alpha: palette.brightness == Brightness.dark ? 0.025 : 0.02,
                    ),
                  ),
                ),
              ),
            ),
          AnimatedContainer(
            duration: animDuration,
            color: Colors.transparent,
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Masthead(
                          palette: palette,
                          preset: widget.preset,
                          route: widget.route,
                          onPresetChanged: widget.onPresetChanged,
                          onRouteChanged: widget.onRouteChanged,
                          onDownloadTap: () =>
                              openExternalUrl(QuireLandingPage._releasesUrl),
                        ),
                        const SizedBox(height: 18),
                        Container(height: 1, color: palette.divider),
                        if (widget.route == LandingRoute.home) ...[
                          const SizedBox(height: 44),
                          _HeroSection(
                            palette: palette,
                            onDownloadTap: () =>
                                openExternalUrl(QuireLandingPage._releasesUrl),
                            onSourceTap: () =>
                                openExternalUrl(QuireLandingPage._githubUrl),
                          ),
                          const SizedBox(height: 64),
                          Container(height: 1, color: palette.divider),
                          const SizedBox(height: 52),
                          _FeatureLedger(palette: palette),
                          const SizedBox(height: 60),
                          Container(height: 1, color: palette.divider),
                          const SizedBox(height: 48),
                          _ColophonSection(
                            palette: palette,
                            onDownloadTap: () =>
                                openExternalUrl(QuireLandingPage._releasesUrl),
                            onSpecsTap: () => openExternalUrl(
                              QuireLandingPage._readmeUrl,
                            ),
                            onSourceTap: () =>
                                openExternalUrl(QuireLandingPage._githubUrl),
                          ),
                        ] else if (widget.route == LandingRoute.privacy) ...[
                          const SizedBox(height: 36),
                          _LegalDocumentView(
                            palette: palette,
                            eyebrow: 'PRIVACY POLICY',
                            title: 'Privacy Policy',
                            intro:
                                'Quire is designed as a local-first, bloat-free e-book reader. Your library, reading progress, and notes stay on your device unless you explicitly configure an external catalog or sync provider.',
                            sections: _privacySections,
                            onBackHome: () =>
                                widget.onRouteChanged?.call(LandingRoute.home),
                            onContactTap: () =>
                                openExternalUrl(QuireLandingPage._githubUrl),
                          ),
                        ] else ...[
                          const SizedBox(height: 36),
                          _LegalDocumentView(
                            palette: palette,
                            eyebrow: 'TERMS & CONDITIONS',
                            title: 'Terms & Conditions',
                            intro:
                                'By installing or using Quire (including the Android, iOS, and web builds), you agree to the terms below governing the use of the application and its optional integrations.',
                            sections: _termsSections,
                            onBackHome: () =>
                                widget.onRouteChanged?.call(LandingRoute.home),
                            onContactTap: () =>
                                openExternalUrl(QuireLandingPage._githubUrl),
                          ),
                        ],
                        const SizedBox(height: 44),
                        _Footer(
                          palette: palette,
                          route: widget.route,
                          onRouteChanged: widget.onRouteChanged,
                          onSourceTap: () =>
                              openExternalUrl(QuireLandingPage._githubUrl),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Masthead extends StatelessWidget {
  const _Masthead({
    required this.palette,
    required this.preset,
    required this.route,
    required this.onPresetChanged,
    required this.onRouteChanged,
    required this.onDownloadTap,
  });

  final SunPalette palette;
  final LandingThemePreset preset;
  final LandingRoute route;
  final ValueChanged<LandingThemePreset> onPresetChanged;
  final ValueChanged<LandingRoute>? onRouteChanged;
  final VoidCallback onDownloadTap;

  @override
  Widget build(BuildContext context) {
    final logoRow = InkWell(
      onTap: () => onRouteChanged?.call(LandingRoute.home),
      borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _QuireMark(palette: palette),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quire',
                style:
                    _editorialSerif(palette, size: 24, weight: FontWeight.w600),
              ),
              Text(
                'Local-first reader · Android & iOS',
                style: TextStyle(fontSize: 12, color: palette.inkMuted),
              ),
            ],
          ),
        ],
      ),
    );

    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _NavLink(
          palette: palette,
          label: 'Privacy',
          active: route == LandingRoute.privacy,
          onTap: () => onRouteChanged?.call(LandingRoute.privacy),
        ),
        _NavLink(
          palette: palette,
          label: 'Terms',
          active: route == LandingRoute.terms,
          onTap: () => onRouteChanged?.call(LandingRoute.terms),
        ),
        const SizedBox(width: 4),
        for (final item in LandingThemePreset.values)
          _ThemeSwatchChip(
            palette: palette,
            item: item,
            selected: item == preset,
            onTap: () => onPresetChanged(item),
          ),
        const SizedBox(width: 4),
        _ActionPill(
          palette: palette,
          label: 'Get APK',
          icon: Icons.download_rounded,
          filled: true,
          onTap: onDownloadTap,
        ),
      ],
    );

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 20,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [logoRow, controls],
      ),
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({
    required this.palette,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final SunPalette palette;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? palette.accent : palette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection({
    required this.palette,
    required this.onDownloadTap,
    required this.onSourceTap,
  });

  final SunPalette palette;
  final VoidCallback onDownloadTap;
  final VoidCallback onSourceTap;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 880;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 2,
          decoration: BoxDecoration(
            color: palette.accent,
            borderRadius: BorderRadius.circular(palette.isEInk ? 0 : 999),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'THE QUIET PRINTED BOOK',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
            color: palette.accent,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'A calm place for books that belong to you.',
          style: _editorialSerif(
            palette,
            size: wide ? 44 : 34,
            height: 1.12,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Quire is a modern, bloat-free e-book reader powered by native Readium and PDFium. Force custom typography, curl through pages at 120Hz, browse Calibre OPDS feeds over LAN, and sync annotations via WebDAV or your own Google Drive.',
          style: TextStyle(
            fontSize: 15.5,
            height: 1.65,
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: 26),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _ActionPill(
              palette: palette,
              label: 'Download Release APK',
              icon: Icons.android_rounded,
              filled: true,
              large: true,
              onTap: onDownloadTap,
            ),
            _ActionPill(
              palette: palette,
              label: 'View Source on GitHub',
              icon: Icons.code_rounded,
              filled: false,
              large: true,
              onTap: onSourceTap,
            ),
          ],
        ),
        const SizedBox(height: 28),
        Container(height: 1, color: palette.divider),
        const SizedBox(height: 16),
        Wrap(
          spacing: 24,
          runSpacing: 10,
          children: [
            _SpecBadge(palette: palette, label: 'Formats', value: 'EPUB · CBZ · PDF'),
            _SpecBadge(palette: palette, label: 'Storage', value: 'Local SQLite Vault'),
            _SpecBadge(palette: palette, label: 'Sync', value: 'WebDAV · Drive · OPDS'),
            _SpecBadge(palette: palette, label: 'Bloat', value: 'Zero Ads or Trackers'),
          ],
        ),
      ],
    );

    final preview = _InteractiveBookPreview(palette: palette);

    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          copy,
          const SizedBox(height: 36),
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: preview)),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 6, child: copy),
        const SizedBox(width: 48),
        Expanded(flex: 5, child: preview),
      ],
    );
  }
}

class _InteractiveBookPreview extends StatefulWidget {
  const _InteractiveBookPreview({required this.palette});

  final SunPalette palette;

  @override
  State<_InteractiveBookPreview> createState() => _InteractiveBookPreviewState();
}

class _InteractiveBookPreviewState extends State<_InteractiveBookPreview>
    with SingleTickerProviderStateMixin {
  int _pageIndex = 0;
  double _curlProgress = 0;
  bool _turningForward = true;
  late final AnimationController _animController;
  double _animStart = 0;
  double _animEnd = 0;

  static const _pages = [
    (
      chapter: 'Chapter I · Immersion',
      heading: 'Held like paper, never a dashboard.',
      body:
          'When you open a volume in Quire, toolbars recede. Generous margins, warm cotton paper, and a soft spine crease frame the text without status-bar clutter.\n\nDrag across this page or tap Next to peel the leaf.',
      footer: 'Page 1 · 18%',
    ),
    (
      chapter: 'Chapter II · Typography',
      heading: 'Override stubborn publisher styles.',
      body:
          'Tune line height, paragraph spacing, first-line indent, justification, and hyphenation independently of publisher CSS. Sideload .ttf/.otf typefaces or fetch Google Fonts offline into your vault.',
      footer: 'Page 2 · 49%',
    ),
    (
      chapter: 'Chapter III · Yours Alone',
      heading: 'Calibre OPDS & serverless sync.',
      body:
          'Connect directly to your Calibre Content Server on the local network, anchor highlights with Readium CFIs so notes survive font changes, and sync JSON state via WebDAV or Google Drive.',
      footer: 'Page 3 · 84%',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        final t = Curves.easeOutCubic.transform(_animController.value);
        setState(() {
          _curlProgress = _animStart + (_animEnd - _animStart) * t;
        });
      });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _stepPage(bool forward) {
    if (forward && _pageIndex >= _pages.length - 1) return;
    if (!forward && _pageIndex <= 0) return;

    if (widget.palette.isEInk) {
      setState(() {
        _pageIndex += forward ? 1 : -1;
        _curlProgress = 0;
      });
      return;
    }

    _turningForward = forward;
    _animStart = 0;
    _animEnd = 1;
    _animController.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        _pageIndex += forward ? 1 : -1;
        _curlProgress = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final current = _pages[_pageIndex];
    final nextIdx = (_pageIndex + (_turningForward ? 1 : -1)).clamp(0, _pages.length - 1);
    final underneath = _pages[nextIdx];
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 12);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onHorizontalDragStart: (d) {
            if (palette.isEInk) return;
            _animController.stop();
          },
          onHorizontalDragUpdate: (d) {
            if (palette.isEInk) return;
            final box = context.findRenderObject() as RenderBox?;
            final w = (box?.size.width ?? 360).clamp(200, 600);
            final delta = -d.delta.dx / w;
            setState(() {
              if (_curlProgress == 0) {
                _turningForward = delta >= 0;
              }
              final canTurn = _turningForward
                  ? _pageIndex < _pages.length - 1
                  : _pageIndex > 0;
              if (!canTurn) return;
              final signed = _turningForward ? delta : -delta;
              _curlProgress = (_curlProgress + signed * 1.4).clamp(0.0, 0.96);
            });
          },
          onHorizontalDragEnd: (_) {
            if (palette.isEInk || _curlProgress <= 0) return;
            final commit = _curlProgress > 0.25;
            _animStart = _curlProgress;
            _animEnd = commit ? 1.0 : 0.0;
            _animController.forward(from: 0).then((_) {
              if (!mounted) return;
              setState(() {
                if (commit) {
                  _pageIndex = (_pageIndex + (_turningForward ? 1 : -1))
                      .clamp(0, _pages.length - 1);
                }
                _curlProgress = 0;
              });
            });
          },
          child: AspectRatio(
            aspectRatio: 0.74,
            child: Container(
              decoration: BoxDecoration(
                color: palette.surfacePaperWhite,
                borderRadius: radius,
                border: Border.all(color: palette.divider, width: 1),
                boxShadow: palette.isEInk
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: palette.brightness == Brightness.dark ? 0.45 : 0.10,
                          ),
                          blurRadius: 28,
                          offset: const Offset(0, 14),
                        ),
                      ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Uncovered page underneath
                  _MockBookSheet(palette: palette, data: _curlProgress > 0 ? underneath : current),
                  // Interactive curled outgoing page when dragging/turning
                  if (_curlProgress > 0 && !palette.isEInk)
                    CustomPaint(
                      painter: _CurlPreviewPainter(
                        palette: palette,
                        progress: _curlProgress,
                        forward: _turningForward,
                        outgoing: current,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _ActionPill(
              palette: palette,
              label: 'Prev',
              icon: Icons.chevron_left_rounded,
              filled: false,
              onTap: _pageIndex > 0 ? () => _stepPage(false) : null,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  palette.isEInk
                      ? 'E-Ink (${_pageIndex + 1}/${_pages.length})'
                      : 'Drag or tap (${_pageIndex + 1}/${_pages.length})',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: palette.inkMuted),
                ),
              ),
            ),
            _ActionPill(
              palette: palette,
              label: 'Next',
              trailingIcon: Icons.chevron_right_rounded,
              filled: false,
              onTap: _pageIndex < _pages.length - 1 ? () => _stepPage(true) : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _MockBookSheet extends StatelessWidget {
  const _MockBookSheet({required this.palette, required this.data});

  final SunPalette palette;
  final ({String chapter, String heading, String body, String footer}) data;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          color: palette.surfacePaperWhite,
          padding: const EdgeInsets.fromLTRB(30, 22, 26, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                data.chapter,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: palette.inkMuted.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                data.heading,
                style: _editorialSerif(palette, size: 22, height: 1.24),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Text(
                  data.body,
                  style: TextStyle(
                    fontFamily: 'Literata',
                    fontFamilyFallback: const ['Georgia', 'serif'],
                    fontSize: 14.5,
                    height: 1.68,
                    color: palette.ink.withValues(alpha: 0.92),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    data.footer,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: palette.inkMuted.withValues(alpha: 0.75),
                    ),
                  ),
                  Container(
                    width: 22,
                    height: 2,
                    color: palette.accent,
                  ),
                ],
              ),
            ],
          ),
        ),
        // Left bookbinding spine crease
        if (!palette.isEInk)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.08),
                    Colors.white.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CurlPreviewPainter extends CustomPainter {
  _CurlPreviewPainter({
    required this.palette,
    required this.progress,
    required this.forward,
    required this.outgoing,
  });

  final SunPalette palette;
  final double progress;
  final bool forward;
  final ({String chapter, String heading, String body, String footer}) outgoing;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = progress.clamp(0.0, 1.0);
    final arc = math.sin(t * math.pi);
    final maxSpan = math.sqrt(w * w + h * h);
    final pivotX = forward ? w * (1.02 - t * 1.14) : w * (t * 1.14 - 0.12);
    final pivotY = h * 0.56;
    final tiltRad = ((forward ? -8.5 : 8.5) * arc) * math.pi / 180.0;
    final bowX = (forward ? -14.0 : 14.0) * arc;
    final isDark = palette.brightness == Brightness.dark;

    canvas.save();
    canvas.translate(pivotX, pivotY);
    canvas.rotate(tiltRad);

    // Un-peeled outgoing sheet on the leading side of the fold
    final outPath = Path()
      ..moveTo(0, -maxSpan)
      ..quadraticBezierTo(bowX, 0, 0, maxSpan);
    if (forward) {
      outPath
        ..lineTo(-maxSpan * 1.5, maxSpan)
        ..lineTo(-maxSpan * 1.5, -maxSpan);
    } else {
      outPath
        ..lineTo(maxSpan * 1.5, maxSpan)
        ..lineTo(maxSpan * 1.5, -maxSpan);
    }
    outPath.close();

    canvas.save();
    canvas.clipPath(outPath);
    canvas.rotate(-tiltRad);
    canvas.translate(-pivotX, -pivotY);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = palette.surfacePaperWhite,
    );
    _paintPageCopy(canvas, size, outgoing, mirror: false);
    canvas.restore();

    // Shadow cast onto the newly uncovered page
    final shadowDir = forward ? 1.0 : -1.0;
    final shadowW = 16.0 + 34.0 * arc;
    final shadowPath = Path()
      ..moveTo(0, -maxSpan)
      ..quadraticBezierTo(bowX, 0, 0, maxSpan)
      ..lineTo(shadowDir * shadowW, maxSpan)
      ..quadraticBezierTo(
        bowX + shadowDir * shadowW,
        0,
        shadowDir * shadowW,
        -maxSpan,
      )
      ..close();
    canvas.drawPath(
      shadowPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: forward
              ? [
                  Colors.black.withValues(alpha: isDark ? 0.55 : 0.24),
                  Colors.transparent,
                ]
              : [
                  Colors.transparent,
                  Colors.black.withValues(alpha: isDark ? 0.55 : 0.24),
                ],
        ).createShader(Rect.fromLTRB(
          math.min(0, shadowDir * shadowW),
          0,
          math.max(0, shadowDir * shadowW),
          1,
        )),
    );

    // 3D curled cylinder flap
    final flapDir = forward ? -1.0 : 1.0;
    final flapW = math.min(w * 0.36, 22.0 + w * 0.24 * arc);
    final flapPath = Path()
      ..moveTo(0, -maxSpan)
      ..quadraticBezierTo(bowX, 0, 0, maxSpan)
      ..lineTo(flapDir * flapW, maxSpan)
      ..quadraticBezierTo(
        bowX + flapDir * flapW * 1.05,
        0,
        flapDir * flapW,
        -maxSpan,
      )
      ..close();

    final base = palette.surfacePaperWhite;
    final edge = Color.lerp(base, Colors.black, isDark ? 0.28 : 0.12)!;
    final highlight = Color.lerp(base, Colors.white, isDark ? 0.14 : 0.55)!;
    final back = Color.lerp(
      base,
      isDark ? Colors.white : const Color(0xFFE6D9C3),
      isDark ? 0.08 : 0.38,
    )!;

    canvas.save();
    canvas.clipPath(flapPath);
    canvas.drawPath(
      flapPath,
      Paint()
        ..shader = LinearGradient(
          begin: forward ? Alignment.centerRight : Alignment.centerLeft,
          end: forward ? Alignment.centerLeft : Alignment.centerRight,
          colors: [edge, highlight, back, edge],
          stops: const [0, 0.25, 0.78, 1],
        ).createShader(Rect.fromLTRB(
          math.min(0, flapDir * flapW),
          0,
          math.max(0, flapDir * flapW),
          1,
        )),
    );
    // Faint mirrored back-print
    canvas.save();
    canvas.scale(-1, 1);
    canvas.rotate(-tiltRad);
    canvas.translate(-pivotX, -pivotY);
    _paintPageCopy(canvas, size, outgoing, mirror: true);
    canvas.restore();
    canvas.restore();

    canvas.restore();
  }

  void _paintPageCopy(
    Canvas canvas,
    Size size,
    ({String chapter, String heading, String body, String footer}) data, {
    required bool mirror,
  }) {
    final alpha = mirror ? 0.13 : 0.92;
    final headingPainter = TextPainter(
      text: TextSpan(
        text: data.heading,
        style: _editorialSerif(
          palette,
          size: 22,
          height: 1.24,
          color: palette.ink.withValues(alpha: mirror ? 0.16 : 1),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 56);
    headingPainter.paint(canvas, const Offset(30, 56));

    final bodyPainter = TextPainter(
      text: TextSpan(
        text: data.body,
        style: TextStyle(
          fontFamily: 'Literata',
          fontFamilyFallback: const ['Georgia', 'serif'],
          fontSize: 14.5,
          height: 1.68,
          color: palette.ink.withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 56);
    bodyPainter.paint(canvas, Offset(30, 56 + headingPainter.height + 16));
  }

  @override
  bool shouldRepaint(covariant _CurlPreviewPainter old) =>
      old.progress != progress ||
      old.forward != forward ||
      old.palette != palette ||
      old.outgoing != outgoing;
}

class _FeatureLedger extends StatelessWidget {
  const _FeatureLedger({required this.palette});

  final SunPalette palette;

  static const _items = [
    (
      num: '01',
      title: 'Dual Readium & PDFium Engines',
      desc:
          'Native Kotlin/Swift Readium toolkits handle EPUB 2/3, CBZ comics, and Media Overlays, paired with PDFium (pdfrx) for fast fixed-layout PDFs with dark-mode inversion and zoom lock.',
    ),
    (
      num: '02',
      title: 'Tactile 3D Page Curl & E-Ink',
      desc:
          'Interactive 120Hz page curl and crisp slide transitions rendered over the live page, plus a strict zero-animation high-contrast E-Ink mode for reflective displays.',
    ),
    (
      num: '03',
      title: 'Granular CSS & Typeface Vault',
      desc:
          'Force-override publisher styles for margins, line height, paragraph spacing, indents, justification, and hyphenation. Sideload .ttf/.otf fonts or download Google Fonts offline.',
    ),
    (
      num: '04',
      title: 'Calibre OPDS & Local Network',
      desc:
          'Browse and import directly from your local Calibre Content Server or public OPDS 1.2/2.0 catalogs with automatic LAN permission handling on Android 17+.',
    ),
    (
      num: '05',
      title: 'CFI Highlights & Read Aloud',
      desc:
          'Persist reading progress, bookmarks, and margin notes using Readium Locators and EPUB CFIs so annotations survive font and screen changes, plus background TTS media controls.',
    ),
    (
      num: '06',
      title: 'Serverless Sync & SQLite Vault',
      desc:
          'Embedded Drift SQLite storage keeps books and fonts private on-device, with Last-Write-Wins JSON sync over WebDAV or your own Google Drive appDataFolder.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final twoCols = MediaQuery.sizeOf(context).width >= 780;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CAPABILITIES LEDGER',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
            color: palette.accent,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Power-user control tucked neatly behind calm paper.',
          style: _editorialSerif(palette, size: 28),
        ),
        const SizedBox(height: 28),
        if (!twoCols)
          Column(
            children: [
              for (var i = 0; i < _items.length; i++) ...[
                _LedgerEntry(palette: palette, item: _items[i]),
                if (i < _items.length - 1) Container(height: 1, color: palette.divider),
              ],
            ],
          )
        else
          Column(
            children: [
              for (var i = 0; i < _items.length; i += 2) ...[
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 28),
                          child: _LedgerEntry(palette: palette, item: _items[i]),
                        ),
                      ),
                      Container(width: 1, color: palette.divider),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 28),
                          child: _LedgerEntry(palette: palette, item: _items[i + 1]),
                        ),
                      ),
                    ],
                  ),
                ),
                if (i + 2 < _items.length) Container(height: 1, color: palette.divider),
              ],
            ],
          ),
      ],
    );
  }
}

class _LedgerEntry extends StatelessWidget {
  const _LedgerEntry({required this.palette, required this.item});

  final SunPalette palette;
  final ({String num, String title, String desc}) item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.num,
            style: TextStyle(
              fontFamily: 'Literata',
              fontFamilyFallback: const ['Georgia', 'serif'],
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: palette.accent,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: _editorialSerif(palette, size: 19),
                ),
                const SizedBox(height: 6),
                Text(
                  item.desc,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.6,
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ColophonSection extends StatelessWidget {
  const _ColophonSection({
    required this.palette,
    required this.onDownloadTap,
    required this.onSpecsTap,
    required this.onSourceTap,
  });

  final SunPalette palette;
  final VoidCallback onDownloadTap;
  final VoidCallback onSpecsTap;
  final VoidCallback onSourceTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 16);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: radius,
        border: Border.all(color: palette.divider),
      ),
      child: Wrap(
        spacing: 28,
        runSpacing: 20,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'READY TO SIDELOAD',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Grab the signed Android release or build from source.',
                  style: _editorialSerif(palette, size: 25),
                ),
                const SizedBox(height: 8),
                Text(
                  'Split arm64-v8a / armeabi-v7a / x86_64 APKs and Play App Bundles are built cleanly via GitHub Actions on every release tag.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.55,
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ActionPill(
                palette: palette,
                label: 'Latest Releases',
                icon: Icons.download_rounded,
                filled: true,
                onTap: onDownloadTap,
              ),
              _ActionPill(
                palette: palette,
                label: 'Documentation',
                icon: Icons.menu_book_rounded,
                filled: false,
                onTap: onSpecsTap,
              ),
              _ActionPill(
                palette: palette,
                label: 'GitHub',
                icon: Icons.open_in_new_rounded,
                filled: false,
                onTap: onSourceTap,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegalDocumentView extends StatelessWidget {
  const _LegalDocumentView({
    required this.palette,
    required this.eyebrow,
    required this.title,
    required this.intro,
    required this.sections,
    required this.onBackHome,
    required this.onContactTap,
  });

  final SunPalette palette;
  final String eyebrow;
  final String title;
  final String intro;
  final List<({String num, String title, String body})> sections;
  final VoidCallback onBackHome;
  final VoidCallback onContactTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 16);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ActionPill(
              palette: palette,
              label: 'Back to Quire',
              icon: Icons.arrow_back_rounded,
              filled: false,
              onTap: onBackHome,
            ),
            const SizedBox(height: 28),
            Container(
              width: 36,
              height: 2,
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(palette.isEInk ? 0 : 999),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              eyebrow,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.4,
                color: palette.accent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: _editorialSerif(
                palette,
                size: 38,
                height: 1.15,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Effective date: January 1, 2027',
              style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
            ),
            const SizedBox(height: 20),
            Text(
              intro,
              style: TextStyle(
                fontSize: 15.5,
                height: 1.68,
                color: palette.ink.withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(height: 28),
            Container(height: 1, color: palette.divider),
            for (var i = 0; i < sections.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sections[i].num,
                      style: TextStyle(
                        fontFamily: 'Literata',
                        fontFamilyFallback: const ['Georgia', 'serif'],
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sections[i].title,
                            style: _editorialSerif(palette, size: 20),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            sections[i].body,
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.68,
                              color: palette.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < sections.length - 1)
                Container(height: 1, color: palette.divider),
            ],
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: radius,
                border: Border.all(color: palette.divider),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Questions or requests',
                          style: _editorialSerif(palette, size: 18),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Open an issue or contact the maintainer at github.com/snorflux/Quire.',
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _ActionPill(
                    palette: palette,
                    label: 'GitHub',
                    icon: Icons.open_in_new_rounded,
                    filled: false,
                    onTap: onContactTap,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _privacySections = <({String num, String title, String body})>[
  (
    num: '01',
    title: 'No Analytics, Ads, or Accounts',
    body:
        'Quire does not require user registration and contains zero advertising SDKs, behavioral tracking, or developer analytics servers. We do not collect, sell, or share personal reading telemetry.',
  ),
  (
    num: '02',
    title: 'On-Device Library & Reading Data',
    body:
        'All imported e-books (EPUB, CBZ, PDF), extracted cover images, custom .ttf/.otf fonts, reading progress locators, bookmarks, highlights, margin notes, and typography profiles are stored locally on your device inside app-private storage and an embedded SQLite database.',
  ),
  (
    num: '03',
    title: 'Device Permissions',
    body:
        '• Storage & Document Picker: Accessed only when you explicitly import book files, custom fonts, or select a watched folder on Android.\n'
        '• Local Network Access (Android 17+): Requested only when you connect to a local network address (such as a Calibre Content Server or LAN WebDAV host) to browse or download books.\n'
        '• Audio & Media Controls: Used locally on-device for background Text-to-Speech playback.',
  ),
  (
    num: '04',
    title: 'Optional External Services You Configure',
    body:
        'Quire only makes network requests when you initiate them:\n'
        '• OPDS & Calibre Feeds: Connects directly to the catalog URL and credentials (stored locally) that you supply.\n'
        '• WebDAV Sync: Reads and writes lightweight reading-state JSON files strictly to the WebDAV endpoint you configure.\n'
        '• Google Drive Sync: Only used if you opt in; state files are placed inside your own Google Drive appDataFolder.\n'
        '• Google Fonts: Downloading a typeface in Typeface Vault fetches font files from Google Fonts for offline use.',
  ),
  (
    num: '05',
    title: 'Data Deletion & Children’s Privacy',
    body:
        'Because Quire does not run a central backend, deleting books in the app, clearing app storage, or uninstalling Quire permanently removes your local data. If you enabled optional WebDAV or Google Drive sync, those files remain in your own server or Drive account until deleted there. Quire is not directed at children under 13.',
  ),
  (
    num: '06',
    title: 'Policy Updates',
    body:
        'We may update this Privacy Policy if new integrations or platform permissions are added to Quire. Material changes will be reflected by updating the effective date on this page and in the project repository.',
  ),
];

const _termsSections = <({String num, String title, String body})>[
  (
    num: '01',
    title: 'Acceptance of Terms',
    body:
        'By downloading, installing, or using Quire, you agree to these Terms & Conditions. If you do not agree, discontinue use and uninstall the application.',
  ),
  (
    num: '02',
    title: 'Software Scope & Open-Source Components',
    body:
        'Quire is a local-first document and e-book reader built with Flutter, Readium toolkits, PDFium (pdfrx), Drift, and third-party open-source libraries, each remaining subject to its respective open-source license terms.',
  ),
  (
    num: '03',
    title: 'User Content & Copyright Responsibility',
    body:
        'Quire is a neutral reading tool and does not host, sell, or distribute copyrighted books. You are solely responsible for all EPUB, CBZ, PDF, font, and OPDS catalog content you import, store, or sync, and for ensuring you hold the legal right to access and use those files. Quire does not strip or circumvent third-party DRM.',
  ),
  (
    num: '04',
    title: 'Optional Sync & Third-Party Catalogs',
    body:
        'OPDS servers (including local Calibre instances), WebDAV hosts, Google Drive, and Google Fonts are operated independently of Quire. We do not guarantee their uptime, accuracy, or security, and recommend keeping independent backups of important books and annotations.',
  ),
  (
    num: '05',
    title: 'Disclaimer of Warranties & Liability',
    body:
        'Quire is provided on an "AS IS" and "AS AVAILABLE" basis without warranties of any kind, express or implied, including fitness for a particular purpose or uninterrupted availability. To the maximum extent permitted by applicable law, the author and contributors shall not be liable for any indirect, incidental, or consequential damages, including data loss.',
  ),
  (
    num: '06',
    title: 'Changes to These Terms',
    body:
        'We may revise these Terms & Conditions from time to time as Quire evolves. Continued use of Quire after an update constitutes acceptance of the revised terms.',
  ),
];

class _Footer extends StatelessWidget {
  const _Footer({
    required this.palette,
    required this.route,
    required this.onRouteChanged,
    required this.onSourceTap,
  });

  final SunPalette palette;
  final LandingRoute route;
  final ValueChanged<LandingRoute>? onRouteChanged;
  final VoidCallback onSourceTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        spacing: 20,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Quire · Flutter · Readium · PDFium · Drift',
            style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
          ),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              InkWell(
                onTap: () => onRouteChanged?.call(LandingRoute.privacy),
                child: Text(
                  'Privacy Policy',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: route == LandingRoute.privacy
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: route == LandingRoute.privacy
                        ? palette.accent
                        : palette.inkMuted,
                  ),
                ),
              ),
              InkWell(
                onTap: () => onRouteChanged?.call(LandingRoute.terms),
                child: Text(
                  'Terms & Conditions',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: route == LandingRoute.terms
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: route == LandingRoute.terms
                        ? palette.accent
                        : palette.inkMuted,
                  ),
                ),
              ),
              InkWell(
                onTap: onSourceTap,
                child: Text(
                  'github.com/snorflux/Quire',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.accent,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuireMark extends StatelessWidget {
  const _QuireMark({required this.palette});

  final SunPalette palette;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 10);
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: palette.accent,
        borderRadius: radius,
        border: Border.all(color: palette.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        'icons/Icon-192.png',
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Center(
          child: Text(
            'Q',
            style: _editorialSerif(
              palette,
              size: 22,
              color: palette.accentInk,
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeSwatchChip extends StatelessWidget {
  const _ThemeSwatchChip({
    required this.palette,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final SunPalette palette;
  final LandingThemePreset item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 999);
    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.surfaceElevated : palette.surfacePaperWhite,
          borderRadius: radius,
          border: Border.all(
            color: selected ? palette.accent : palette.divider,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: item.palette.canvasWarm,
                shape: BoxShape.circle,
                border: Border.all(color: item.palette.ink.withValues(alpha: 0.45)),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.palette,
    required this.label,
    required this.filled,
    this.icon,
    this.trailingIcon,
    this.large = false,
    this.onTap,
  });

  final SunPalette palette;
  final String label;
  final bool filled;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool large;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 999);
    final disabled = onTap == null;
    final fg = filled
        ? palette.accentInk
        : (disabled ? palette.inkMuted.withValues(alpha: 0.4) : palette.ink);
    final bg = filled ? palette.accent : palette.surfacePaperWhite;

    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: large ? 20 : 14,
          vertical: large ? 12 : 8,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: filled ? null : Border.all(color: palette.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: large ? 17 : 15, color: fg),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: large ? 14 : 12.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: 6),
              Icon(trailingIcon, size: large ? 17 : 15, color: fg),
            ],
          ],
        ),
      ),
    );
  }
}

class _SpecBadge extends StatelessWidget {
  const _SpecBadge({
    required this.palette,
    required this.label,
    required this.value,
  });

  final SunPalette palette;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: palette.inkMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
      ],
    );
  }
}

class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final rng = math.Random(17);
    const step = 28.0;
    for (double y = 0; y < size.height; y += step) {
      for (double x = 0; x < size.width; x += step) {
        final ox = rng.nextDouble() * step;
        final oy = rng.nextDouble() * step;
        canvas.drawCircle(Offset(x + ox, y + oy), 0.7, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter old) => old.color != color;
}

TextStyle _editorialSerif(
  SunPalette palette, {
  double size = 22,
  FontWeight weight = FontWeight.w600,
  double height = 1.2,
  double letterSpacing = -0.3,
  Color? color,
}) =>
    TextStyle(
      fontFamily: 'Literata',
      fontFamilyFallback: const ['Georgia', 'serif'],
      fontSize: size,
      height: height,
      letterSpacing: letterSpacing,
      fontWeight: weight,
      color: color ?? palette.ink,
    );
