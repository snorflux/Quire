import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../../library/domain/book.dart';
import '../../domain/tts_controller.dart';
import '../reader_controller.dart';

class TtsMiniPlayer extends StatelessWidget {
  const TtsMiniPlayer({
    super.key,
    required this.ttsState,
    required this.config,
    required this.usesMediaOverlays,
    required this.onTogglePlayPause,
    required this.onPrevious,
    required this.onNext,
    required this.onStop,
    required this.onCycleRate,
    required this.onOpenSettings,
  });

  final TtsPlaybackState ttsState;
  final TtsConfig config;
  final bool usesMediaOverlays;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onStop;
  final VoidCallback onCycleRate;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final isPlaying = ttsState == TtsPlaybackState.playing;
    final isLoading = ttsState == TtsPlaybackState.loading;
    final radius = BorderRadius.circular(palette.isEInk ? 4 : 999);

    final inner = Container(
      decoration: BoxDecoration(
        color: palette.isEInk
            ? palette.surfacePaperWhite
            : palette.surfacePaperWhite.withValues(alpha: 0.90),
        borderRadius: radius,
        border: Border.all(
          color: palette.isEInk ? palette.ink : palette.divider,
          width: palette.isEInk ? 1.5 : 1,
        ),
        boxShadow: palette.isEInk
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF211D19).withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: isPlaying ? palette.accent : palette.inkMuted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            usesMediaOverlays ? 'Media overlay' : 'Read aloud',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.skip_previous_rounded, size: 20, color: palette.ink),
            onPressed: onPrevious,
          ),
          if (isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: palette.accent,
                ),
              ),
            )
          else
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 24,
                color: palette.accent,
              ),
              onPressed: onTogglePlayPause,
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.skip_next_rounded, size: 20, color: palette.ink),
            onPressed: onNext,
          ),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onCycleRate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(palette.isEInk ? 2 : 999),
                border: palette.isEInk
                    ? Border.all(color: palette.divider)
                    : null,
              ),
              child: Text(
                '${config.rate.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')}×',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.ink,
                ),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.tune_rounded, size: 18, color: palette.inkMuted),
            onPressed: onOpenSettings,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, size: 18, color: palette.inkMuted),
            onPressed: onStop,
          ),
        ],
      ),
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

class TtsVoiceSheet extends ConsumerStatefulWidget {
  const TtsVoiceSheet({super.key, required this.book});

  final Book book;

  @override
  ConsumerState<TtsVoiceSheet> createState() => _TtsVoiceSheetState();
}

class _TtsVoiceSheetState extends ConsumerState<TtsVoiceSheet> {
  List<TtsVoiceOption>? _voices;

  @override
  void initState() {
    super.initState();
    _loadVoices();
  }

  Future<void> _loadVoices() async {
    final voices = await ref
        .read(readerSessionProvider(widget.book).notifier)
        .availableTtsVoices();
    if (mounted) setState(() => _voices = voices);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final session = ref.watch(readerSessionProvider(widget.book));
    final controller = ref.read(readerSessionProvider(widget.book).notifier);
    final config = session.ttsConfig;

    return SunSheet(
      subtitle: 'Read Aloud',
      title: 'Voice & Speech',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SunSliderTile(
            label: 'Reading speed',
            valueText: '${config.rate.toStringAsFixed(2)}×',
            value: config.rate,
            min: 0.5,
            max: 2.0,
            divisions: 15,
            onChanged: (v) =>
                controller.updateTtsConfig(config.copyWith(rate: v)),
          ),
          SunSliderTile(
            label: 'Pitch',
            valueText: config.pitch.toStringAsFixed(2),
            value: config.pitch,
            min: 0.6,
            max: 1.5,
            divisions: 9,
            onChanged: (v) =>
                controller.updateTtsConfig(config.copyWith(pitch: v)),
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: palette.divider),
          const SizedBox(height: 12),
          Text(
            'System voices',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.inkMuted,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: _voices == null
                ? Center(
                    child: CircularProgressIndicator(color: palette.accent),
                  )
                : _voices!.isEmpty
                    ? Text(
                        'Using device default voice.',
                        style: TextStyle(color: palette.inkMuted),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _voices!.length,
                        separatorBuilder: (_, _) =>
                            Container(height: 1, color: palette.divider),
                        itemBuilder: (_, i) {
                          final voice = _voices![i];
                          final selected = config.voiceId == voice.id;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              voice.name,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: palette.ink,
                              ),
                            ),
                            subtitle: Text(
                              voice.locale,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.inkMuted,
                              ),
                            ),
                            trailing: selected
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: palette.accent,
                                  )
                                : null,
                            onTap: () => controller.updateTtsConfig(
                              config.copyWith(
                                voiceId: voice.id,
                                voiceLocale: voice.locale,
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
