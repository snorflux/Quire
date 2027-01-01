import 'package:audio_service/audio_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'features/reader/data/tts_audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  late final SunTtsAudioHandler ttsHandler;
  try {
    ttsHandler = await AudioService.init(
      builder: () => SunTtsAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'dev.sunreader.tts',
        androidNotificationChannelName: 'Sun Reader Audio & TTS',
        androidNotificationOngoing: true,
      ),
    );
  } catch (_) {
    // Fallback if background audio service is unavailable (e.g., tests).
    ttsHandler = SunTtsAudioHandler();
  }

  runApp(
    ProviderScope(
      overrides: [
        ttsAudioHandlerProvider.overrideWithValue(ttsHandler),
      ],
      child: const SunReaderApp(),
    ),
  );
}
