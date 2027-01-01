import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/sun_reader_theme.dart';
import '../../../library/domain/book.dart';
import '../../domain/reader_preferences.dart';
import '../../domain/typography_profile.dart';
import '../reader_controller.dart';

class AdvancedReaderDrawer extends ConsumerStatefulWidget {
  const AdvancedReaderDrawer({super.key, required this.book});

  final Book book;

  @override
  ConsumerState<AdvancedReaderDrawer> createState() =>
      _AdvancedReaderDrawerState();
}

class _AdvancedReaderDrawerState extends ConsumerState<AdvancedReaderDrawer> {
  final _cssController = TextEditingController();
  final _regexPatternController = TextEditingController();
  final _regexReplaceController = TextEditingController();
  bool _cssSeeded = false;
  int _tab = 0; // 0 = Publisher CSS / PDF, 1 = Power Modes, 2 = Gestures & Hardware

  @override
  void dispose() {
    _cssController.dispose();
    _regexPatternController.dispose();
    _regexReplaceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final session = ref.watch(readerSessionProvider(widget.book));
    final prefs = ref.watch(readerPreferencesProvider);
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    final profile = session.typography;

    if (!_cssSeeded && session.isReady) {
      _cssController.text = profile.customCss;
      _cssSeeded = true;
    }

    final width = math.min(368.0, MediaQuery.sizeOf(context).width * 0.88);
    final isPdf = widget.book.format == BookFormat.pdf;

    return Drawer(
      width: width,
      backgroundColor: palette.surfacePaperWhite,
      shape: RoundedRectangleBorder(
        borderRadius: palette.isEInk
            ? BorderRadius.zero
            : const BorderRadius.horizontal(left: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Advanced',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: palette.accent,
                          ),
                        ),
                        Text(
                          'Reader Overrides',
                          style: SunReaderTheme.editorialTitle(palette, size: 22),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: Icon(Icons.close_rounded, color: palette.inkMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(palette.isEInk ? 4 : 999),
                ),
                child: Row(
                  children: [
                    _DrawerTabPill(
                      label: isPdf ? 'PDF' : 'Publisher CSS',
                      selected: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                    _DrawerTabPill(
                      label: 'Power Modes',
                      selected: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                    _DrawerTabPill(
                      label: 'Gestures',
                      selected: _tab == 2,
                      onTap: () => setState(() => _tab = 2),
                    ),
                  ],
                ),
              ),
            ),
            Container(height: 1, color: palette.divider),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                children: [
                  if (_tab == 0)
                    ..._buildCssOrPdfTab(
                      palette: palette,
                      isPdf: isPdf,
                      prefs: prefs,
                      profile: profile,
                      controller: controller,
                    )
                  else if (_tab == 1)
                    ..._buildPowerModesTab(
                      palette: palette,
                      prefs: prefs,
                      session: session,
                      controller: controller,
                    )
                  else
                    ..._buildGesturesTab(
                      palette: palette,
                      prefs: prefs,
                      session: session,
                      controller: controller,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCssOrPdfTab({
    required SunPalette palette,
    required bool isPdf,
    required ReaderPreferences prefs,
    required TypographyProfile profile,
    required ReaderSessionController controller,
  }) {
    if (isPdf) {
      return [
        const _SectionHeader('PDF Engine (PDFium)'),
        SunSwitchTile(
          title: 'Dark-mode color inversion',
          subtitle: 'Invert page ink and background for night reading.',
          value: prefs.pdfInvertColors,
          onChanged: (v) => controller.updatePreferences(
            prefs.copyWith(pdfInvertColors: v),
          ),
        ),
        SunSwitchTile(
          title: 'Zoom-lock',
          subtitle: 'Prevent accidental sideways panning while reading.',
          value: prefs.pdfZoomLock,
          onChanged: (v) => controller.updatePreferences(
            prefs.copyWith(pdfZoomLock: v),
          ),
        ),
      ];
    }

    return [
      const _SectionHeader('Publisher Styles'),
      SunSwitchTile(
        title: 'Force override publisher styles',
        subtitle: 'Replace embedded margins, fonts, and spacing.',
        value: profile.overridePublisherStyles,
        onChanged: (v) => controller.updateTypography(
          profile.copyWith(overridePublisherStyles: v),
        ),
      ),
      const SizedBox(height: 6),
      SunSliderTile(
        label: 'Paragraph spacing',
        valueText: '${profile.paragraphSpacingEm.toStringAsFixed(1)} em',
        value: profile.paragraphSpacingEm,
        min: 0.0,
        max: 2.0,
        divisions: 20,
        onChanged: (v) => controller.updateTypography(
          profile.copyWith(paragraphSpacingEm: v),
        ),
      ),
      SunSliderTile(
        label: 'First-line indent',
        valueText: '${profile.textIndentEm.toStringAsFixed(1)} em',
        value: profile.textIndentEm,
        min: 0.0,
        max: 3.0,
        divisions: 15,
        onChanged: (v) => controller.updateTypography(
          profile.copyWith(textIndentEm: v),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Alignment',
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: palette.ink,
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (final align in TextAlignmentMode.values) ...[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => controller.updateTypography(
                  profile.copyWith(alignment: align),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: profile.alignment == align
                        ? palette.ink
                        : palette.surfaceElevated,
                    borderRadius:
                        BorderRadius.circular(palette.isEInk ? 4 : 999),
                    border: palette.isEInk
                        ? Border.all(color: palette.divider)
                        : null,
                  ),
                  child: Text(
                    switch (align) {
                      TextAlignmentMode.start => 'Start',
                      TextAlignmentMode.justify => 'Justify',
                      TextAlignmentMode.left => 'Left',
                    },
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: profile.alignment == align
                          ? palette.canvasWarm
                          : palette.ink,
                    ),
                  ),
                ),
              ),
            ),
            if (align != TextAlignmentMode.values.last) const SizedBox(width: 8),
          ],
        ],
      ),
      const SizedBox(height: 8),
      SunSwitchTile(
        title: 'CSS hyphenation',
        value: profile.hyphenation == HyphenationMode.auto,
        onChanged: (v) => controller.updateTypography(
          profile.copyWith(
            hyphenation: v ? HyphenationMode.auto : HyphenationMode.none,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Container(height: 1, color: palette.divider),
      const SizedBox(height: 16),
      const _SectionHeader('Custom CSS'),
      TextField(
        controller: _cssController,
        maxLines: 3,
        style: TextStyle(fontSize: 12.5, color: palette.ink),
        decoration: SunReaderTheme.inputDecoration(
          palette,
          hintText: 'p { letter-spacing: 0.02em; }',
        ),
      ),
      const SizedBox(height: 10),
      SunPillButton(
        label: 'Apply custom CSS',
        style: SunPillStyle.secondary,
        compact: true,
        expand: true,
        onTap: () => controller.updateTypography(
          profile.copyWith(customCss: _cssController.text),
        ),
      ),
      const SizedBox(height: 20),
      Container(height: 1, color: palette.divider),
      const SizedBox(height: 16),
      const _SectionHeader('Regex Text Cleanup'),
      if (profile.regexRules.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'Strip unwanted headers, page numbers, or watermarks while reading aloud or exporting.',
            style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
          ),
        ),
      for (var i = 0; i < profile.regexRules.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: palette.surfaceElevated.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 10),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: profile.regexRules[i].enabled,
                  onChanged: (v) {
                    final rules = List<RegexCleanupRule>.of(profile.regexRules);
                    rules[i] = rules[i].copyWith(enabled: v ?? true);
                    controller
                        .updateTypography(profile.copyWith(regexRules: rules));
                  },
                ),
                Expanded(
                  child: Text(
                    '/${profile.regexRules[i].pattern}/ → "${profile.regexRules[i].replacement}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: palette.ink),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded,
                      size: 16, color: palette.inkMuted),
                  onPressed: () {
                    final rules = List<RegexCleanupRule>.of(profile.regexRules)
                      ..removeAt(i);
                    controller
                        .updateTypography(profile.copyWith(regexRules: rules));
                  },
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _regexPatternController,
              style: TextStyle(fontSize: 12.5, color: palette.ink),
              decoration: SunReaderTheme.inputDecoration(
                palette,
                hintText: 'Pattern',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _regexReplaceController,
              style: TextStyle(fontSize: 12.5, color: palette.ink),
              decoration: SunReaderTheme.inputDecoration(
                palette,
                hintText: 'Replace',
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Add rule',
            icon: Icon(Icons.add_circle_rounded, color: palette.accent),
            onPressed: () {
              final pattern = _regexPatternController.text.trim();
              if (pattern.isEmpty) return;
              final rules = [
                ...profile.regexRules,
                RegexCleanupRule(
                  pattern: pattern,
                  replacement: _regexReplaceController.text,
                ),
              ];
              _regexPatternController.clear();
              _regexReplaceController.clear();
              controller.updateTypography(profile.copyWith(regexRules: rules));
            },
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildPowerModesTab({
    required SunPalette palette,
    required ReaderPreferences prefs,
    required ReaderSessionState session,
    required ReaderSessionController controller,
  }) {
    return [
      const _SectionHeader('Display & Comfort'),
      SunSwitchTile(
        title: 'E-Ink high-contrast mode',
        subtitle: 'Pure black & white, zero animations or shadows.',
        value: prefs.eInkMode,
        onChanged: (v) =>
            controller.updatePreferences(prefs.copyWith(eInkMode: v)),
      ),
      SunSwitchTile(
        title: 'Subtle paper grain',
        subtitle: 'Gentle organic texture across the reading page.',
        value: prefs.paperGrainEnabled,
        onChanged: (v) =>
            controller.updatePreferences(prefs.copyWith(paperGrainEnabled: v)),
      ),
      const SizedBox(height: 8),
      Text(
        'Page turn effect',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: palette.ink,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        'Google Play Books-style 3D page curl, slide, or instant.',
        style: TextStyle(fontSize: 12, color: palette.inkMuted),
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(palette.isEInk ? 4 : 999),
        ),
        child: Row(
          children: [
            for (final mode in PageTurnAnimation.values)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => controller.updatePreferences(
                    prefs.copyWith(pageTurnAnimation: mode),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: prefs.pageTurnAnimation == mode
                          ? palette.surfacePaperWhite
                          : Colors.transparent,
                      borderRadius:
                          BorderRadius.circular(palette.isEInk ? 2 : 999),
                      border: (prefs.pageTurnAnimation == mode && palette.isEInk)
                          ? Border.all(color: palette.ink)
                          : null,
                    ),
                    child: Text(
                      switch (mode) {
                        PageTurnAnimation.curl => '3D Curl',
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
              ),
          ],
        ),
      ),
      const SizedBox(height: 4),
      if (session.hardwareAccelerationSupported)
        SunSwitchTile(
          title: 'Hardware acceleration',
          subtitle: 'Use GPU layers for WebView rendering & page curls.',
          value: prefs.hardwareAccelerationEnabled,
          onChanged: (v) => controller.updatePreferences(
            prefs.copyWith(hardwareAccelerationEnabled: v),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Hardware acceleration is managed automatically by Metal/WebKit on iOS.',
            style: TextStyle(fontSize: 12, color: palette.inkMuted),
          ),
        ),
      SunSwitchTile(
        title: 'Warm blue-light filter',
        value: prefs.warmFilterEnabled,
        onChanged: (v) => controller.updatePreferences(
          prefs.copyWith(warmFilterEnabled: v),
        ),
      ),
      if (prefs.warmFilterEnabled) ...[
        SunSliderTile(
          label: 'Filter intensity',
          valueText: '${(prefs.warmFilterOpacity * 100).round()}%',
          value: prefs.warmFilterOpacity,
          min: 0.02,
          max: 0.60,
          onChanged: (v) => controller.updatePreferences(
            prefs.copyWith(warmFilterOpacity: v),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final argb in const [0xFFFFB74D, 0xFFE6C28B, 0xFFFF8A65])
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => controller.updatePreferences(
                    prefs.copyWith(warmFilterColorArgb: argb),
                  ),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Color(argb),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: prefs.warmFilterColorArgb == argb
                            ? palette.ink
                            : palette.divider,
                        width: prefs.warmFilterColorArgb == argb ? 2.2 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      SunSliderTile(
        label: 'Screen dimmer',
        valueText: '${(prefs.screenDimOpacity * 100).round()}%',
        value: prefs.screenDimOpacity,
        min: 0.0,
        max: 0.72,
        onChanged: (v) => controller.updatePreferences(
          prefs.copyWith(screenDimOpacity: v),
        ),
      ),
      const SizedBox(height: 10),
      Container(height: 1, color: palette.divider),
      const SizedBox(height: 14),
      const _SectionHeader('Hands-Free Reading'),
      SunSwitchTile(
        title: 'Auto-advance pages',
        value: session.autoScrollActive,
        onChanged: (_) => controller.toggleAutoScroll(),
      ),
      if (session.autoScrollActive)
        SunSliderTile(
          label: 'Advance pace',
          valueText: '${prefs.autoScrollSpeedPxPerSec.round()} px/s',
          value: prefs.autoScrollSpeedPxPerSec.clamp(8.0, 80.0),
          min: 8.0,
          max: 80.0,
          onChanged: (v) => controller.updatePreferences(
            prefs.copyWith(autoScrollSpeedPxPerSec: v),
          ),
        ),
    ];
  }

  List<Widget> _buildGesturesTab({
    required SunPalette palette,
    required ReaderPreferences prefs,
    required ReaderSessionState session,
    required ReaderSessionController controller,
  }) {
    return [
      const _SectionHeader('Hardware Keys'),
      if (session.hardwareKeysSupported)
        SunSwitchTile(
          title: 'Volume keys turn pages',
          value: prefs.volumeKeysTurnPages,
          onChanged: (v) => controller.updatePreferences(
            prefs.copyWith(volumeKeysTurnPages: v),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Volume-key page turns are unavailable on iOS due to Apple App Store guidelines.',
            style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
          ),
        ),
      const SizedBox(height: 8),
      Container(height: 1, color: palette.divider),
      const SizedBox(height: 16),
      const _SectionHeader('Edge Slide Gestures'),
      _EdgeActionPicker(
        label: 'Left edge slide',
        value: prefs.leftEdgeAction,
        onChanged: (a) => controller.updatePreferences(
          prefs.copyWith(leftEdgeAction: a),
        ),
      ),
      const SizedBox(height: 10),
      _EdgeActionPicker(
        label: 'Right edge slide',
        value: prefs.rightEdgeAction,
        onChanged: (a) => controller.updatePreferences(
          prefs.copyWith(rightEdgeAction: a),
        ),
      ),
      const SizedBox(height: 18),
      Container(height: 1, color: palette.divider),
      const SizedBox(height: 16),
      const _SectionHeader('Tap Zones'),
      Text(
        'Tap any cell to cycle its action.',
        style: TextStyle(fontSize: 12.5, color: palette.inkMuted),
      ),
      const SizedBox(height: 10),
      _TapZoneEditorGrid(
        grid: prefs.tapZoneGrid,
        onCycleCell: (index) {
          final updated = List<TapZoneAction>.of(prefs.tapZoneGrid);
          final current = updated[index];
          final values = TapZoneAction.values;
          updated[index] = values[(current.index + 1) % values.length];
          controller.updatePreferences(prefs.copyWith(tapZoneGrid: updated));
        },
      ),
    ];
  }
}

class _DrawerTabPill extends StatelessWidget {
  const _DrawerTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? palette.surfacePaperWhite : Colors.transparent,
            borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 999),
            border: (selected && palette.isEInk)
                ? Border.all(color: palette.ink)
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? palette.ink : palette.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: palette.accent,
        ),
      ),
    );
  }
}

class _EdgeActionPicker extends StatelessWidget {
  const _EdgeActionPicker({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final EdgeGestureAction value;
  final ValueChanged<EdgeGestureAction> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13.5, color: palette.ink),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<EdgeGestureAction>(
              value: value,
              dropdownColor: palette.surfacePaperWhite,
              isDense: true,
              items: [
                for (final action in EdgeGestureAction.values)
                  DropdownMenuItem(
                    value: action,
                    child: Text(
                      _label(action),
                      style: TextStyle(fontSize: 12.5, color: palette.ink),
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }

  String _label(EdgeGestureAction a) => switch (a) {
        EdgeGestureAction.none => 'None',
        EdgeGestureAction.screenDimmer => 'Dimmer',
        EdgeGestureAction.warmFilterIntensity => 'Warmth',
        EdgeGestureAction.fontSize => 'Font Size',
      };
}

class _TapZoneEditorGrid extends StatelessWidget {
  const _TapZoneEditorGrid({
    required this.grid,
    required this.onCycleCell,
  });

  final List<TapZoneAction> grid;
  final ValueChanged<int> onCycleCell;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final radius = BorderRadius.circular(palette.isEInk ? 2 : 10);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 9,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 2.0,
      ),
      itemBuilder: (_, index) {
        return InkWell(
          borderRadius: radius,
          onTap: () => onCycleCell(index),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.surfaceElevated,
              borderRadius: radius,
              border: palette.isEInk
                  ? Border.all(color: palette.divider)
                  : null,
            ),
            child: Text(
              _label(grid[index]),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
          ),
        );
      },
    );
  }

  String _label(TapZoneAction a) => switch (a) {
        TapZoneAction.none => 'None',
        TapZoneAction.nextPage => 'Next',
        TapZoneAction.previousPage => 'Prev',
        TapZoneAction.toggleChrome => 'Menu',
        TapZoneAction.toggleBookmark => 'Bookmark',
        TapZoneAction.toggleTts => 'Listen',
      };
}
