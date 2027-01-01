import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../domain/tts_controller.dart';

/// Background `audio_service` handler wrapping `FlutterTts` with sentence
/// segmentation and OS lock-screen / notification media controls.
class SunTtsAudioHandler extends BaseAudioHandler {
  SunTtsAudioHandler({FlutterTts? tts}) : _tts = tts ?? FlutterTts() {
    _bindTts();
  }

  final FlutterTts _tts;
  final _stateController = StreamController<TtsPlaybackState>.broadcast();

  List<String> _sentences = const [];
  int _index = 0;
  bool _active = false;
  bool _paused = false;
  TtsConfig _config = const TtsConfig();
  VoidCallback? _onQueueFinished;

  Stream<TtsPlaybackState> get ttsStateStream => _stateController.stream;

  void _bindTts() {
    _tts.setCompletionHandler(() {
      if (!_active || _paused) return;
      if (_index + 1 < _sentences.length) {
        _index++;
        unawaited(_speakCurrentSentence());
      } else {
        _active = false;
        final finishedCb = _onQueueFinished;
        if (finishedCb != null) {
          finishedCb();
        } else {
          unawaited(stop());
        }
      }
    });

    _tts.setErrorHandler((_) {
      _active = false;
      _stateController.add(TtsPlaybackState.error);
      playbackState.add(
        playbackState.value.copyWith(
          playing: false,
          processingState: AudioProcessingState.error,
        ),
      );
    });
  }

  /// Splits text into manageable sentences so native engines do not truncate.
  static List<String> splitSentences(String raw) {
    final normalized = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) return const [];
    return normalized
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> speakQueue(
    List<String> sentences, {
    required String bookTitle,
    required String sectionTitle,
    VoidCallback? onQueueFinished,
  }) async {
    _onQueueFinished = onQueueFinished;
    _sentences = sentences;
    _index = 0;
    _paused = false;
    _active = sentences.isNotEmpty;

    mediaItem.add(
      MediaItem(
        id: 'sun_tts_${DateTime.now().millisecondsSinceEpoch}',
        album: bookTitle,
        title: sectionTitle,
      ),
    );

    if (!_active) {
      await stop();
      return;
    }

    await _applyConfig(_config);
    await _speakCurrentSentence();
  }

  Future<void> _speakCurrentSentence() async {
    if (!_active || _index < 0 || _index >= _sentences.length) return;
    _paused = false;
    _stateController.add(TtsPlaybackState.playing);
    playbackState.add(
      playbackState.value.copyWith(
        playing: true,
        processingState: AudioProcessingState.ready,
        controls: const [
          MediaControl.skipToPrevious,
          MediaControl.pause,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
      ),
    );
    await _tts.speak(_sentences[_index]);
  }

  @override
  Future<void> play() async {
    if (_sentences.isEmpty) return;
    _active = true;
    await _speakCurrentSentence();
  }

  @override
  Future<void> pause() async {
    _paused = true;
    await _tts.stop();
    _stateController.add(TtsPlaybackState.paused);
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.ready,
        controls: const [
          MediaControl.skipToPrevious,
          MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
      ),
    );
  }

  @override
  Future<void> skipToNext() async {
    if (_sentences.isEmpty) return;
    await _tts.stop();
    if (_index + 1 < _sentences.length) {
      _index++;
      _active = true;
      await _speakCurrentSentence();
    } else {
      _onQueueFinished?.call();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_sentences.isEmpty) return;
    await _tts.stop();
    _index = (_index - 1).clamp(0, _sentences.length - 1);
    _active = true;
    await _speakCurrentSentence();
  }

  @override
  Future<void> stop() async {
    _active = false;
    _paused = false;
    _sentences = const [];
    await _tts.stop();
    _stateController.add(TtsPlaybackState.idle);
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.idle,
        controls: const [],
      ),
    );
    await super.stop();
  }

  Future<void> updateTtsConfig(TtsConfig config) async {
    _config = config;
    await _applyConfig(config);
    if (_active && !_paused) {
      await _tts.stop();
      await _speakCurrentSentence();
    }
  }

  Future<void> _applyConfig(TtsConfig config) async {
    // flutter_tts expects 0.0..1.0 where 0.5 corresponds to 1.0x speed.
    final ttsRate = (config.rate * 0.5).clamp(0.15, 1.0);
    await _tts.setSpeechRate(ttsRate);
    await _tts.setPitch(config.pitch.clamp(0.5, 2.0));
    if (config.voiceId != null && config.voiceLocale != null) {
      await _tts.setVoice({
        'name': config.voiceId!,
        'locale': config.voiceLocale!,
      });
    }
  }

  Future<List<TtsVoiceOption>> listVoices() async {
    final raw = await _tts.getVoices;
    if (raw is! List) return const [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map(
          (m) => TtsVoiceOption(
            id: m['name']?.toString() ?? '',
            name: m['name']?.toString() ?? 'Voice',
            locale: m['locale']?.toString() ?? '',
          ),
        )
        .where((v) => v.id.isNotEmpty)
        .toList(growable: false);
  }
}
