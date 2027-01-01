import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/sun_reader_theme.dart';
import 'providers.dart';
import 'router.dart';

class SunReaderApp extends ConsumerWidget {
  const SunReaderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(readerPreferencesProvider);

    return MaterialApp(
      title: 'Quire',
      debugShowCheckedModeBanner: false,
      theme: SunReaderTheme.fromPreferences(prefs),
      onGenerateRoute: AppRouter.onGenerateRoute,
      initialRoute: AppRoutes.library,
    );
  }
}
