import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../features/library/domain/book.dart';
import '../../features/library/presentation/widgets/tactile_press.dart';
import '../theme/sun_reader_theme.dart';

/// Calm editorial page scaffold with SafeArea, serif header, and soft divider.
class SunScaffold extends StatelessWidget {
  const SunScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.loading = false,
    this.banner,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;
  final bool loading;
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;

    return Scaffold(
      backgroundColor: palette.canvasWarm,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
              child: Row(
                children: [
                  if (showBack)
                    IconButton(
                      tooltip: 'Back',
                      icon: Icon(Icons.arrow_back_rounded, color: palette.ink),
                      onPressed: onBack ?? () => Navigator.of(context).pop(),
                    )
                  else
                    const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: palette.accent,
                            ),
                          ),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SunReaderTheme.editorialTitle(
                            palette,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            Container(height: 1, color: palette.divider),
            if (loading)
              LinearProgressIndicator(
                minHeight: 2,
                color: palette.accent,
                backgroundColor: palette.surfaceElevated,
              ),
            ?banner,
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// Tactile matte bottom sheet container with 24px rounded top and quiet handle.
class SunSheet extends StatelessWidget {
  const SunSheet({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(22, 10, 22, 24),
    this.avoidKeyboard = false,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final bool avoidKeyboard;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final bottomInset =
        avoidKeyboard ? MediaQuery.viewInsetsOf(context).bottom : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: palette.surfacePaperWhite,
        borderRadius: palette.isEInk
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: palette.divider, width: palette.isEInk ? 1.5 : 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: palette.divider,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                if (title != null || trailing != null) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (subtitle != null && subtitle!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Text(
                                  subtitle!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                            if (title != null)
                              Text(
                                title!,
                                style: SunReaderTheme.editorialTitle(
                                  palette,
                                  size: 20,
                                ),
                              ),
                          ],
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Physical-edition book cover with 4px rounded corners, left spine crease,
/// ambient paper-table shadow, and linen/buckram cloth fallback.
class SunBookCover extends StatelessWidget {
  const SunBookCover({
    super.key,
    required this.book,
    this.compact = false,
    this.elevated = true,
  });

  final Book book;
  final bool compact;
  final bool elevated;

  static const _clothPalettes = [
    Color(0xFF5D2A24), // Oxblood
    Color(0xFF283D34), // Library green
    Color(0xFF253242), // Prussian slate
    Color(0xFF6B5028), // Ochre buckram
    Color(0xFF47303F), // Mulberry cloth
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final coverPath = book.coverPath;
    final hasFile = coverPath != null && File(coverPath).existsSync();
    final radius = BorderRadius.circular(palette.isEInk ? 1 : 4);

    return AspectRatio(
      aspectRatio: 2 / 3,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: palette.surfaceElevated,
          border: Border.all(
            color: palette.isEInk
                ? palette.divider
                : palette.divider.withValues(alpha: 0.85),
            width: palette.isEInk ? 1.5 : 0.75,
          ),
          boxShadow: (palette.isEInk || !elevated)
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF211D19)
                        .withValues(alpha: compact ? 0.08 : 0.12),
                    blurRadius: compact ? 6 : 12,
                    offset: Offset(0, compact ? 2 : 5),
                    spreadRadius: compact ? 0 : -2,
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasFile)
                Image.file(File(coverPath), fit: BoxFit.cover)
              else
                _ClothCoverFallback(book: book, compact: compact),
              if (!palette.isEInk)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: compact ? 4 : 7,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.14),
                          Colors.black.withValues(alpha: 0.18),
                          Colors.white.withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.42, 0.62, 1.0],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClothCoverFallback extends StatelessWidget {
  const _ClothCoverFallback({required this.book, required this.compact});

  final Book book;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final hash = book.id.codeUnits.fold(0, (a, b) => a + b);
    final bg = palette.isEInk
        ? palette.surfacePaperWhite
        : SunBookCover._clothPalettes[hash % SunBookCover._clothPalettes.length];
    final fg = palette.isEInk ? palette.ink : const Color(0xFFF6EFE4);

    if (compact) {
      return ColoredBox(
        color: bg,
        child: Center(
          child: Text(
            book.format.name.toUpperCase(),
            style: TextStyle(
              color: fg,
              fontSize: 8.5,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 96;
        return ColoredBox(
          color: bg,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isNarrow ? 10 : 14,
              isNarrow ? 10 : 14,
              isNarrow ? 8 : 12,
              isNarrow ? 8 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 1,
                  width: isNarrow ? 16 : 26,
                  color: fg.withValues(alpha: 0.45),
                ),
                SizedBox(height: isNarrow ? 6 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Text(
                          book.title,
                          maxLines: isNarrow ? 3 : 4,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: isNarrow ? 10.5 : 15,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                      ),
                      if (!isNarrow && book.authors.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          book.authors,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: fg.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  book.format.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: isNarrow ? 8 : 9.5,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w600,
                    color: fg.withValues(alpha: 0.68),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Standardized tactile switch row (terracotta track when on, cream thumb).
class SunSwitchTile extends StatelessWidget {
  const SunSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final dur = palette.isEInk ? Duration.zero : const Duration(milliseconds: 160);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: palette.ink,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: palette.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 14),
            AnimatedContainer(
              duration: dur,
              curve: Curves.easeOutCubic,
              width: 46,
              height: 26,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: value
                    ? palette.accent
                    : (palette.isEInk
                        ? palette.canvasWarm
                        : palette.surfaceElevated),
                border: Border.all(
                  color: value ? palette.accent : palette.divider,
                  width: palette.isEInk ? 1.5 : 1,
                ),
              ),
              child: AnimatedAlign(
                duration: dur,
                curve: Curves.easeOutCubic,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value
                        ? (palette.isEInk
                            ? palette.accentInk
                            : const Color(0xFFFCF9F4))
                        : palette.inkMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standardized slider control with clean label + tabular value badge.
class SunSliderTile extends StatelessWidget {
  const SunSliderTile({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 999),
                  border: palette.isEInk
                      ? Border.all(color: palette.divider)
                      : null,
                ),
                child: Text(
                  valueText,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: palette.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

enum SunPillStyle { primary, accent, secondary, outline }

/// Calm, tactile pill button replacing boxed uppercase buttons.
class SunPillButton extends StatelessWidget {
  const SunPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailingIcon,
    this.style = SunPillStyle.primary,
    this.compact = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final IconData? trailingIcon;
  final SunPillStyle style;
  final bool compact;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final disabled = onTap == null;

    final Color bg;
    final Color fg;
    final BorderSide? border;
    switch (style) {
      case SunPillStyle.primary:
        bg = palette.ink;
        fg = palette.canvasWarm;
        border = null;
      case SunPillStyle.accent:
        bg = palette.accent;
        fg = palette.accentInk;
        border = null;
      case SunPillStyle.secondary:
        bg = palette.surfaceElevated;
        fg = palette.ink;
        border = palette.isEInk ? BorderSide(color: palette.divider) : null;
      case SunPillStyle.outline:
        bg = Colors.transparent;
        fg = palette.ink;
        border = BorderSide(
          color: palette.isEInk ? palette.ink : palette.divider,
        );
    }

    final pill = TactilePress(
      onTap: onTap,
      child: Opacity(
        opacity: disabled ? 0.45 : 1.0,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 13 : 18,
            vertical: compact ? 8 : 11,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(palette.isEInk ? 4 : 999),
            border: border != null ? Border.fromBorderSide(border) : null,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 15 : 16, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 12.5 : 13.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 6),
                Icon(trailingIcon, size: compact ? 15 : 16, color: fg),
              ],
            ],
          ),
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: pill) : pill;
  }
}
