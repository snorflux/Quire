import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// Subtle editorial press feedback that automatically disables in E-Ink mode.
class TactilePress extends StatefulWidget {
  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isEInk = context.sunPalette.isEInk;
    final duration = isEInk ? Duration.zero : const Duration(milliseconds: 110);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: (!isEInk && _pressed) ? 0.978 : 1.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: (!isEInk && _pressed) ? 0.86 : 1.0,
          duration: duration,
          child: widget.child,
        ),
      ),
    );
  }
}
