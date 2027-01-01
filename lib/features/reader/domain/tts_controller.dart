enum TtsPlaybackState { idle, loading, playing, paused, error }

class TtsConfig {
  const TtsConfig({
    this.rate = 1.0,
    this.pitch = 1.0,
    this.voiceId,
    this.voiceLocale,
  });

  /// Relative speed multiplier (`1.0` = normal, `0.5`..`2.0`).
  final double rate;
  final double pitch;
  final String? voiceId;
  final String? voiceLocale;

  TtsConfig copyWith({
    double? rate,
    double? pitch,
    String? voiceId,
    String? voiceLocale,
  }) =>
      TtsConfig(
        rate: rate ?? this.rate,
        pitch: pitch ?? this.pitch,
        voiceId: voiceId ?? this.voiceId,
        voiceLocale: voiceLocale ?? this.voiceLocale,
      );
}

class TtsVoiceOption {
  const TtsVoiceOption({
    required this.id,
    required this.name,
    required this.locale,
  });

  final String id;
  final String name;
  final String locale;
}

/// Background TTS + Readium Media Overlay playback contract backed by `audio_service`.
abstract interface class TtsController {
  Stream<TtsPlaybackState> get stateStream;
  bool get usesMediaOverlays;

  Future<void> startReading({required String bookTitle});
  Future<void> pause();
  Future<void> resume();
  Future<void> next();
  Future<void> previous();
  Future<void> stop();
  Future<void> updateConfig(TtsConfig config);
  Future<List<TtsVoiceOption>> availableVoices();
  Future<void> dispose();
}
