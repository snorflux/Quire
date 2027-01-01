import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/sun_reader_theme.dart';
import '../../../library/domain/book.dart';
import '../../../library/presentation/library_controller.dart';
import '../../domain/reader_preferences.dart';
import '../../domain/typography_profile.dart';
import '../reader_controller.dart';

class TypographySheet extends ConsumerWidget {
  const TypographySheet({
    super.key,
    required this.book,
    required this.onOpenAdvanced,
  });

  final Book book;
  final VoidCallback onOpenAdvanced;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.sunPalette;
    final session = ref.watch(readerSessionProvider(book));
    final prefs = ref.watch(readerPreferencesProvider);
    final controller = ref.read(readerSessionProvider(book).notifier);
    final customFonts = ref.watch(customFontsProvider).value ?? const [];
    final profile = session.typography;

    final fontFamilies = <String>[
      'System',
      'serif',
      'sans-serif',
      ...customFonts.map((f) => f.familyName),
    ];

    return SunSheet(
      title: 'Typography & Paper',
      trailing: SunPillButton(
        label: 'Overrides',
        icon: Icons.tune_rounded,
        style: SunPillStyle.secondary,
        compact: true,
        onTap: () {
          Navigator.of(context).pop();
          onOpenAdvanced();
        },
      ),
      child: Flexible(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _PaperSwatchCard(
                    label: 'Paper',
                    bg: const Color(0xFFFCF9F4),
                    fg: const Color(0xFF211D19),
                    selected:
                        !prefs.eInkMode && prefs.themeMode == ReaderThemeMode.paper,
                    onTap: () => controller.updatePreferences(
                      prefs.copyWith(
                        themeMode: ReaderThemeMode.paper,
                        eInkMode: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _PaperSwatchCard(
                    label: 'Sepia',
                    bg: const Color(0xFFF6ECD9),
                    fg: const Color(0xFF2B2116),
                    selected:
                        !prefs.eInkMode && prefs.themeMode == ReaderThemeMode.sepia,
                    onTap: () => controller.updatePreferences(
                      prefs.copyWith(
                        themeMode: ReaderThemeMode.sepia,
                        eInkMode: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _PaperSwatchCard(
                    label: 'Night',
                    bg: const Color(0xFF171614),
                    fg: const Color(0xFFD1CCC4),
                    selected:
                        !prefs.eInkMode && prefs.themeMode == ReaderThemeMode.night,
                    onTap: () => controller.updatePreferences(
                      prefs.copyWith(
                        themeMode: ReaderThemeMode.night,
                        eInkMode: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _PaperSwatchCard(
                    label: 'E-Ink',
                    bg: Colors.white,
                    fg: Colors.black,
                    selected: prefs.eInkMode,
                    onTap: () => controller.updatePreferences(
                      prefs.copyWith(eInkMode: !prefs.eInkMode),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: palette.divider),
              const SizedBox(height: 14),
              Text(
                'Typeface',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.inkMuted,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final family in fontFamilies)
                    _TypefacePill(
                      family: family,
                      selected: profile.fontFamily == family,
                      onTap: () => controller.updateTypography(
                        profile.copyWith(fontFamily: family),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              _StepperPillRow(
                label: 'Font size',
                valueText: '${profile.fontSizePt.toStringAsFixed(0)} pt',
                onDecrement: () => controller.updateTypography(
                  profile.copyWith(
                    fontSizePt: (profile.fontSizePt - 1).clamp(11.0, 38.0),
                  ),
                ),
                onIncrement: () => controller.updateTypography(
                  profile.copyWith(
                    fontSizePt: (profile.fontSizePt + 1).clamp(11.0, 38.0),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _StepperPillRow(
                label: 'Line height',
                valueText: profile.lineHeight.toStringAsFixed(2),
                onDecrement: () => controller.updateTypography(
                  profile.copyWith(
                    lineHeight: (profile.lineHeight - 0.1).clamp(1.0, 2.5),
                  ),
                ),
                onIncrement: () => controller.updateTypography(
                  profile.copyWith(
                    lineHeight: (profile.lineHeight + 0.1).clamp(1.0, 2.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _StepperPillRow(
                label: 'Page margins',
                valueText: '${profile.horizontalMarginPx.toStringAsFixed(0)} px',
                onDecrement: () => controller.updateTypography(
                  profile.copyWith(
                    horizontalMarginPx:
                        (profile.horizontalMarginPx - 4).clamp(4.0, 56.0),
                  ),
                ),
                onIncrement: () => controller.updateTypography(
                  profile.copyWith(
                    horizontalMarginPx:
                        (profile.horizontalMarginPx + 4).clamp(4.0, 56.0),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: palette.divider),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Page turn',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius:
                          BorderRadius.circular(palette.isEInk ? 4 : 999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final mode in PageTurnAnimation.values)
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => controller.updatePreferences(
                              prefs.copyWith(pageTurnAnimation: mode),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: prefs.pageTurnAnimation == mode
                                    ? palette.surfacePaperWhite
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(
                                  palette.isEInk ? 2 : 999,
                                ),
                                border: (prefs.pageTurnAnimation == mode &&
                                        palette.isEInk)
                                    ? Border.all(color: palette.ink)
                                    : null,
                              ),
                              child: Text(
                                switch (mode) {
                                  PageTurnAnimation.curl => 'Curl',
                                  PageTurnAnimation.slide => 'Slide',
                                  PageTurnAnimation.none => 'Off',
                                },
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: prefs.pageTurnAnimation == mode
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: prefs.pageTurnAnimation == mode
                                      ? palette.ink
                                      : palette.inkMuted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SunSwitchTile(
                title: 'Continuous scroll',
                value: profile.scrollMode,
                onChanged: (v) => controller.updateTypography(
                  profile.copyWith(scrollMode: v),
                ),
              ),
              SunSwitchTile(
                title: 'Subtle paper grain',
                value: prefs.paperGrainEnabled,
                onChanged: (v) => controller.updatePreferences(
                  prefs.copyWith(paperGrainEnabled: v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaperSwatchCard extends StatelessWidget {
  const _PaperSwatchCard({
    required this.label,
    required this.bg,
    required this.fg,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color bg;
  final Color fg;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final radius = BorderRadius.circular(palette.isEInk ? 4 : 14);
    return Expanded(
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Column(
          children: [
            Container(
              height: 54,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: radius,
                border: Border.all(
                  color: selected ? palette.accent : palette.divider,
                  width: selected ? 2 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                'Aa',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? palette.accent : palette.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypefacePill extends StatelessWidget {
  const _TypefacePill({
    required this.family,
    required this.selected,
    required this.onTap,
  });

  final String family;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final radius = BorderRadius.circular(palette.isEInk ? 4 : 999);
    final label = switch (family) {
      'System' => 'Publisher',
      'serif' => 'Serif',
      'sans-serif' => 'Sans',
      _ => family,
    };

    return InkWell(
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.ink : palette.surfaceElevated,
          borderRadius: radius,
          border: Border.all(
            color: selected ? palette.ink : palette.divider,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: family == 'System' ? null : family,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.canvasWarm : palette.ink,
          ),
        ),
      ),
    );
  }
}

class _StepperPillRow extends StatelessWidget {
  const _StepperPillRow({
    required this.label,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final String valueText;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final radius = BorderRadius.circular(palette.isEInk ? 4 : 999);

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: palette.ink,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: radius,
            border: palette.isEInk ? Border.all(color: palette.divider) : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PillStepBtn(icon: Icons.remove_rounded, onTap: onDecrement),
              SizedBox(
                width: 64,
                child: Text(
                  valueText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: palette.ink,
                  ),
                ),
              ),
              _PillStepBtn(icon: Icons.add_rounded, onTap: onIncrement),
            ],
          ),
        ),
      ],
    );
  }
}

class _PillStepBtn extends StatelessWidget {
  const _PillStepBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        width: 32,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.surfacePaperWhite,
          shape: palette.isEInk ? BoxShape.rectangle : BoxShape.circle,
          border: palette.isEInk ? Border.all(color: palette.divider) : null,
        ),
        child: Icon(icon, size: 16, color: palette.ink),
      ),
    );
  }
}
