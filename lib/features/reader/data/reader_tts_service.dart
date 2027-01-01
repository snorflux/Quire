import 'dart:async';

import 'package:flutter_readium/flutter_readium.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/locator.dart';
import '../domain/reader_engine.dart';
import '../domain/tts_controller.dart';
import '../domain/typography_profile.dart';
import 'readium_reader_adapter.dart';
import 'tts_audio_handler.dart';

/// Coordinates EPUB Readium TTS / Media Overlays and PDF background `audio_service` TTS.
class ReaderTtsService implements TtsController {
  ReaderTtsService({
    required this.engine,
    required this.audioHandler,
    required this.getLocator,
    required this.getTypography,
  });

  final ReaderEngine engine;
  final SunTtsAudioHandler audioHandler;
  final ReaderLocator? Function() getLocator;
  final TypographyProfile Function() getTypography;

  final _stateController = StreamController<TtsPlaybackState>.broadcast();
  StreamSubscription<ReadiumTimebasedState>? _readiumStateSub;
  StreamSubscription<ReadiumExternalPlaybackCommand>? _externalCmdSub;
  StreamSubscription<TtsPlaybackState>? _handlerSub;

  TtsConfig _config = const TtsConfig();
  bool _readiumEnabled = false;
  bool _disposed = false;
  String _bookTitle = 'Sun Reader';

  @override
  Stream<TtsPlaybackState> get stateStream => _stateController.stream;

  @override
  bool get usesMediaOverlays {
    if (engine case final ReadiumReaderAdapter readiumAdapter) {
      return readiumAdapter.publication?.containsMediaOverlays ?? false;
    }
    return false;
  }

  @override
  Future<void> startReading({required String bookTitle}) async {
    _bookTitle = bookTitle;
    if (engine case final ReadiumReaderAdapter readiumAdapter) {
      await _startReadiumTts(readiumAdapter);
      return;
    }
    if (engine case final PdfReaderAdapter pdfAdapter) {
      await _startPdfPageTts(pdfAdapter, pageNumber: pdfAdapter.currentPage);
    }
  }

  Future<void> _startReadiumTts(ReadiumReaderAdapter adapter) async {
    final readium = adapter.readium;
    final pub = adapter.publication;
    if (pub == null) return;

    await _readiumStateSub?.cancel();
    _readiumStateSub = readium.onTimebasedPlayerStateChanged.listen((tb) {
      if (_disposed || _stateController.isClosed) return;
      _stateController.add(switch (tb.state) {
        TimebasedState.playing => TtsPlaybackState.playing,
        TimebasedState.loading => TtsPlaybackState.loading,
        TimebasedState.paused => TtsPlaybackState.paused,
        TimebasedState.failure => TtsPlaybackState.error,
        TimebasedState.none || TimebasedState.ended => TtsPlaybackState.idle,
      });
    });

    await _externalCmdSub?.cancel();
    _externalCmdSub = readium.onExternalPlaybackCommand.listen((cmd) {
      switch (cmd.action) {
        case ExternalPlaybackCommandAction.play:
          unawaited(resume());
        case ExternalPlaybackCommandAction.pause:
          unawaited(pause());
        case ExternalPlaybackCommandAction.togglePlayPause:
          unawaited(pause());
        case ExternalPlaybackCommandAction.next:
          unawaited(next());
        case ExternalPlaybackCommandAction.previous:
          unawaited(previous());
        case ExternalPlaybackCommandAction.seekForward:
        case ExternalPlaybackCommandAction.seekBackward:
        case ExternalPlaybackCommandAction.seekTo:
        case ExternalPlaybackCommandAction.unknown:
          break;
      }
    });

    final locJson = getLocator()?.toJson();
    final startLoc = locJson != null ? Locator.fromJson(locJson) : null;

    if (pub.containsMediaOverlays) {
      await readium.audioEnable(fromLocator: startLoc);
    } else {
      await readium.ttsEnable(
        TTSPreferences(
          speed: _config.rate,
          pitch: _config.pitch,
          voiceIdentifier: _config.voiceId,
        ),
      );
      await readium.setDecorationStyle(
        const ReaderDecorationStyle(
          style: DecorationStyle.highlight,
          tint: Color(0x66B84A27),
        ),
        null,
      );
    }

    _readiumEnabled = true;
    await readium.play(startLoc);
  }

  Future<void> _startPdfPageTts(
    PdfReaderAdapter pdf, {
    required int pageNumber,
  }) async {
    await _handlerSub?.cancel();
    _handlerSub = audioHandler.ttsStateStream.listen((s) {
      if (!_disposed && !_stateController.isClosed) _stateController.add(s);
    });

    final raw = await pdf.extractPageText(pageNumber);
    final cleaned = getTypography().applyRegexCleanup(raw);
    final sentences = SunTtsAudioHandler.splitSentences(cleaned);
    if (sentences.isEmpty) {
      if (pdf.pageCount > 0 && pageNumber < pdf.pageCount) {
        await pdf.goToPage(pageNumber + 1);
        await _startPdfPageTts(pdf, pageNumber: pageNumber + 1);
      } else {
        await stop();
      }
      return;
    }

    await audioHandler.speakQueue(
      sentences,
      bookTitle: _bookTitle,
      sectionTitle: 'Page $pageNumber',
      onQueueFinished: () {
        if (_disposed) return;
        if (pdf.pageCount > 0 && pageNumber < pdf.pageCount) {
          unawaited(
            pdf.goToPage(pageNumber + 1).then(
                  (_) => _startPdfPageTts(pdf, pageNumber: pageNumber + 1),
                ),
          );
        } else {
          unawaited(stop());
        }
      },
    );
  }

  @override
  Future<void> pause() async {
    if (engine case final ReadiumReaderAdapter adapter when _readiumEnabled) {
      await adapter.readium.pause();
    } else {
      await audioHandler.pause();
    }
  }

  @override
  Future<void> resume() async {
    if (engine case final ReadiumReaderAdapter adapter when _readiumEnabled) {
      await adapter.readium.resume();
    } else {
      await audioHandler.play();
    }
  }

  @override
  Future<void> next() async {
    if (engine case final ReadiumReaderAdapter adapter when _readiumEnabled) {
      await adapter.readium.next();
    } else {
      await audioHandler.skipToNext();
    }
  }

  @override
  Future<void> previous() async {
    if (engine case final ReadiumReaderAdapter adapter when _readiumEnabled) {
      await adapter.readium.previous();
    } else {
      await audioHandler.skipToPrevious();
    }
  }

  @override
  Future<void> stop() async {
    if (engine case final ReadiumReaderAdapter adapter when _readiumEnabled) {
      _readiumEnabled = false;
      await adapter.readium.stop();
    }
    await audioHandler.stop();
    if (!_disposed && !_stateController.isClosed) {
      _stateController.add(TtsPlaybackState.idle);
    }
  }

  @override
  Future<void> updateConfig(TtsConfig config) async {
    _config = config;
    if (engine case final ReadiumReaderAdapter adapter when _readiumEnabled) {
      await adapter.readium.ttsSetPreferences(
        TTSPreferences(
          speed: config.rate,
          pitch: config.pitch,
          voiceIdentifier: config.voiceId,
        ),
      );
      if (config.voiceId != null) {
        await adapter.readium.ttsSetVoice(config.voiceId!, null);
      }
    } else {
      await audioHandler.updateTtsConfig(config);
    }
  }

  @override
  Future<List<TtsVoiceOption>> availableVoices() async {
    if (engine is ReadiumReaderAdapter) {
      try {
        final voices =
            await (engine as ReadiumReaderAdapter).readium.ttsGetAvailableVoices();
        return voices
            .map(
              (v) => TtsVoiceOption(
                id: v.identifier,
                name: v.name,
                locale: v.language,
              ),
            )
            .toList(growable: false);
      } catch (_) {
        return audioHandler.listVoices();
      }
    }
    return audioHandler.listVoices();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _readiumStateSub?.cancel();
    await _externalCmdSub?.cancel();
    await _handlerSub?.cancel();
    await stop();
    if (!_stateController.isClosed) {
      await _stateController.close();
    }
  }
}
