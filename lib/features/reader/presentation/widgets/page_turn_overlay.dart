import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/reader_preferences.dart';

enum PageTurnDirection { forward, backward }

typedef _CapturePageCallback = Future<ui.Image?> Function();
typedef _PlayTurnCallback = void Function(
  PageTurnDirection direction,
  ui.Image? snapshot,
);

/// Coordinates page-turn animations (with optional snapshot capture for PDF).
class PageTurnController {
  _CapturePageCallback? _captureCallback;
  _PlayTurnCallback? _playCallback;

  void _attach({
    required _CapturePageCallback capture,
    required _PlayTurnCallback play,
  }) {
    _captureCallback = capture;
    _playCallback = play;
  }

  void _detach() {
    _captureCallback = null;
    _playCallback = null;
  }

  /// Triggers a page-turn transition. When [captureSnapshot] is true, captures
  /// the current Flutter subtree before invoking [play].
  Future<void> trigger(
    PageTurnDirection direction, {
    bool captureSnapshot = false,
  }) async {
    ui.Image? snap;
    if (captureSnapshot && _captureCallback != null) {
      snap = await _captureCallback!();
    }
    _playCallback?.call(direction, snap);
  }
}

/// Renders a Google Play Books–style 3D page-curl or crisp paper-slide overlay
/// over the reading surface. Automatically disables in E-Ink or `none` mode.
class PageTurnOverlay extends StatefulWidget {
  const PageTurnOverlay({
    super.key,
    required this.controller,
    required this.animation,
    required this.eInkMode,
    required this.hardwareAccelerationEnabled,
    required this.paperColor,
    required this.isDarkPaper,
    required this.child,
  });

  final PageTurnController controller;
  final PageTurnAnimation animation;
  final bool eInkMode;
  final bool hardwareAccelerationEnabled;
  final Color paperColor;
  final bool isDarkPaper;
  final Widget child;

  @override
  State<PageTurnOverlay> createState() => _PageTurnOverlayState();
}

class _PageTurnOverlayState extends State<PageTurnOverlay>
    with SingleTickerProviderStateMixin {
  final _boundaryKey = GlobalKey();
  late final AnimationController _anim;
  PageTurnDirection _direction = PageTurnDirection.forward;
  ui.Image? _snapshot;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) {
          _clearSnapshot();
          if (mounted) setState(() {});
        }
      });

    widget.controller._attach(
      capture: _captureSnapshot,
      play: _playTurn,
    );
  }

  @override
  void didUpdateWidget(covariant PageTurnOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach();
      widget.controller._attach(
        capture: _captureSnapshot,
        play: _playTurn,
      );
    }
    if (widget.eInkMode || widget.animation == PageTurnAnimation.none) {
      _anim.stop();
      _clearSnapshot();
    }
  }

  @override
  void dispose() {
    widget.controller._detach();
    _clearSnapshot();
    _anim.dispose();
    super.dispose();
  }

  void _clearSnapshot() {
    _snapshot?.dispose();
    _snapshot = null;
  }

  Future<ui.Image?> _captureSnapshot() async {
    if (widget.eInkMode || widget.animation == PageTurnAnimation.none) {
      return null;
    }
    final boundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize) return null;
    try {
      final ratio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
      return await boundary.toImage(pixelRatio: ratio);
    } catch (_) {
      return null;
    }
  }

  void _playTurn(PageTurnDirection direction, ui.Image? snapshot) {
    if (!mounted ||
        widget.eInkMode ||
        widget.animation == PageTurnAnimation.none) {
      snapshot?.dispose();
      return;
    }
    _clearSnapshot();
    _snapshot = snapshot;
    _direction = direction;
    _anim.duration = widget.animation == PageTurnAnimation.curl
        ? const Duration(milliseconds: 340)
        : const Duration(milliseconds: 240);
    _anim.forward(from: 0.0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final active = _anim.isAnimating &&
        !widget.eInkMode &&
        widget.animation != PageTurnAnimation.none;

    Widget paintLayer = AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        if (!_anim.isAnimating) return const SizedBox.shrink();
        final t = Curves.easeInOutCubic.transform(_anim.value);
        final painter = widget.animation == PageTurnAnimation.curl
            ? _PageCurlPainter(
                progress: t,
                direction: _direction,
                paperColor: widget.paperColor,
                isDarkPaper: widget.isDarkPaper,
                snapshot: _snapshot,
              )
            : _PageSlidePainter(
                progress: t,
                direction: _direction,
                paperColor: widget.paperColor,
                isDarkPaper: widget.isDarkPaper,
                snapshot: _snapshot,
              );
        return CustomPaint(
          painter: painter,
          isComplex: widget.hardwareAccelerationEnabled,
          willChange: widget.hardwareAccelerationEnabled,
          child: const SizedBox.expand(),
        );
      },
    );

    if (widget.hardwareAccelerationEnabled) {
      paintLayer = RepaintBoundary(child: paintLayer);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          key: _boundaryKey,
          child: widget.child,
        ),
        if (active) Positioned.fill(child: IgnorePointer(child: paintLayer)),
      ],
    );
  }
}

class _PageCurlPainter extends CustomPainter {
  const _PageCurlPainter({
    required this.progress,
    required this.direction,
    required this.paperColor,
    required this.isDarkPaper,
    required this.snapshot,
  });

  final double progress;
  final PageTurnDirection direction;
  final Color paperColor;
  final bool isDarkPaper;
  final ui.Image? snapshot;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final t = progress.clamp(0.0, 1.0);
    final isForward = direction == PageTurnDirection.forward;

    // Arch envelope peaks mid-turn (0 -> 1 -> 0) for realistic corner tilt & curl radius.
    final arc = math.sin(t * math.pi);
    final baseProgress = isForward ? (1.0 - t * 1.18) : (t * 1.18 - 0.18);
    final tilt = arc * w * 0.13;

    // Fold edge endpoints: lower corner leads slightly when turning forward.
    final double topX;
    final double bottomX;
    final double ctrlX;
    if (isForward) {
      topX = (baseProgress * w + tilt).clamp(-w * 0.25, w * 1.2);
      bottomX = (baseProgress * w - tilt * 0.65).clamp(-w * 0.25, w * 1.2);
      ctrlX = (topX + bottomX) * 0.5 - arc * 22.0;
    } else {
      topX = (baseProgress * w - tilt).clamp(-w * 0.2, w * 1.25);
      bottomX = (baseProgress * w + tilt * 0.65).clamp(-w * 0.2, w * 1.25);
      ctrlX = (topX + bottomX) * 0.5 + arc * 22.0;
    }

    final foldPath = Path()
      ..moveTo(topX, 0)
      ..quadraticBezierTo(ctrlX, h * 0.5, bottomX, h);

    // 1. Outgoing page snapshot (PDF) or subtle lifting sheet (EPUB/CBZ).
    if (snapshot != null) {
      final clip = Path()..moveTo(topX, 0);
      clip.quadraticBezierTo(ctrlX, h * 0.5, bottomX, h);
      if (isForward) {
        clip.lineTo(0, h);
        clip.lineTo(0, 0);
      } else {
        clip.lineTo(w, h);
        clip.lineTo(w, 0);
      }
      clip.close();

      canvas.save();
      canvas.clipPath(clip);
      final src = Rect.fromLTWH(
        0,
        0,
        snapshot!.width.toDouble(),
        snapshot!.height.toDouble(),
      );
      canvas.drawImageRect(snapshot!, src, Offset.zero & size, Paint());
      canvas.restore();
    } else {
      // Subtle translucent veil on the lifting side to convey page lift without blocking Readium.
      final liftClip = Path()..moveTo(topX, 0);
      liftClip.quadraticBezierTo(ctrlX, h * 0.5, bottomX, h);
      if (isForward) {
        liftClip.lineTo(0, h);
        liftClip.lineTo(0, 0);
      } else {
        liftClip.lineTo(w, h);
        liftClip.lineTo(w, 0);
      }
      liftClip.close();

      canvas.drawPath(
        liftClip,
        Paint()
          ..color = (isDarkPaper ? Colors.black : paperColor)
              .withValues(alpha: 0.14 * (1.0 - t)),
      );
    }

    // 2. Soft cast shadow onto the newly revealed page underneath the fold.
    final shadowWidth = 18.0 + 44.0 * arc;
    final shadowDir = isForward ? 1.0 : -1.0;
    final shadowPath = Path()
      ..moveTo(topX, 0)
      ..quadraticBezierTo(ctrlX, h * 0.5, bottomX, h)
      ..lineTo(bottomX + shadowDir * shadowWidth, h)
      ..quadraticBezierTo(
        ctrlX + shadowDir * shadowWidth,
        h * 0.5,
        topX + shadowDir * shadowWidth,
        0,
      )
      ..close();

    final shadowRect = Rect.fromLTRB(
      math.min(topX, bottomX) - (isForward ? 4 : shadowWidth),
      0,
      math.max(topX, bottomX) + (isForward ? shadowWidth : 4),
      h,
    );
    final shadowAlpha = (isDarkPaper ? 0.52 : 0.22) * (0.45 + 0.55 * arc);
    canvas.drawPath(
      shadowPath,
      Paint()
        ..shader = LinearGradient(
          begin: isForward ? Alignment.centerLeft : Alignment.centerRight,
          end: isForward ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            Colors.black.withValues(alpha: shadowAlpha),
            Colors.black.withValues(alpha: shadowAlpha * 0.35),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(shadowRect),
    );

    // 3. 3D Curled Paper Cylinder Strip (backside of turning leaf + specular highlight).
    final curlWidth = (16.0 + 40.0 * arc).clamp(12.0, 56.0);
    final curlDir = isForward ? -1.0 : 1.0;
    final curlPath = Path()
      ..moveTo(topX, 0)
      ..quadraticBezierTo(ctrlX, h * 0.5, bottomX, h)
      ..lineTo(bottomX + curlDir * curlWidth, h)
      ..quadraticBezierTo(
        ctrlX + curlDir * curlWidth * 1.08,
        h * 0.5,
        topX + curlDir * curlWidth,
        0,
      )
      ..close();

    final curlBounds = curlPath.getBounds();
    final curlBase = Color.lerp(
      paperColor,
      isDarkPaper ? Colors.white : const Color(0xFFDCCFB8),
      isDarkPaper ? 0.08 : 0.32,
    )!;
    final curlHighlight = Color.lerp(
      paperColor,
      Colors.white,
      isDarkPaper ? 0.16 : 0.55,
    )!;
    final curlEdge = Color.lerp(
      paperColor,
      Colors.black,
      isDarkPaper ? 0.35 : 0.12,
    )!;

    canvas.drawPath(
      curlPath,
      Paint()
        ..shader = LinearGradient(
          begin: isForward ? Alignment.centerRight : Alignment.centerLeft,
          end: isForward ? Alignment.centerLeft : Alignment.centerRight,
          colors: [
            curlEdge.withValues(alpha: 0.94),
            curlHighlight.withValues(alpha: 0.96),
            curlBase.withValues(alpha: 0.92),
            paperColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.28, 0.68, 1.0],
        ).createShader(curlBounds),
    );

    // Crisp leading crease line on the turning fold.
    canvas.drawPath(
      foldPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.black.withValues(alpha: isDarkPaper ? 0.45 : 0.14),
    );
  }

  @override
  bool shouldRepaint(covariant _PageCurlPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.direction != direction ||
      oldDelegate.paperColor != paperColor ||
      oldDelegate.snapshot != snapshot;
}

class _PageSlidePainter extends CustomPainter {
  const _PageSlidePainter({
    required this.progress,
    required this.direction,
    required this.paperColor,
    required this.isDarkPaper,
    required this.snapshot,
  });

  final double progress;
  final PageTurnDirection direction;
  final Color paperColor;
  final bool isDarkPaper;
  final ui.Image? snapshot;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final isForward = direction == PageTurnDirection.forward;
    final offset = isForward ? -progress * w : progress * w;

    if (snapshot != null) {
      canvas.save();
      canvas.translate(offset, 0);
      final src = Rect.fromLTWH(
        0,
        0,
        snapshot!.width.toDouble(),
        snapshot!.height.toDouble(),
      );
      canvas.drawImageRect(snapshot!, src, Offset.zero & size, Paint());
      canvas.restore();
    }

    final edgeX = isForward ? (w + offset) : offset;
    final shadowWidth = 26.0;
    final shadowRect = Rect.fromLTWH(
      isForward ? edgeX : edgeX - shadowWidth,
      0,
      shadowWidth,
      h,
    );
    canvas.drawRect(
      shadowRect,
      Paint()
        ..shader = LinearGradient(
          begin: isForward ? Alignment.centerLeft : Alignment.centerRight,
          end: isForward ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            Colors.black.withValues(alpha: isDarkPaper ? 0.42 : 0.18),
            Colors.transparent,
          ],
        ).createShader(shadowRect),
    );
  }

  @override
  bool shouldRepaint(covariant _PageSlidePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.direction != direction ||
      oldDelegate.snapshot != snapshot;
}
