import 'package:material_ui/material_ui.dart';

import '../features/library/domain/book.dart';
import '../features/library/presentation/library_screen.dart';
import '../features/opds/presentation/opds_screen.dart';
import '../features/reader/presentation/reader_shell_screen.dart';
import '../features/sync/presentation/sync_settings_screen.dart';

class AppRoutes {
  static const library = '/';
  static const reader = '/reader';
  static const opds = '/opds';
  static const sync = '/sync';
}

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    return switch (settings.name) {
      AppRoutes.reader when settings.arguments is Book => MaterialPageRoute<void>(
          builder: (_) => ReaderShellScreen(book: settings.arguments! as Book),
        ),
      AppRoutes.opds => MaterialPageRoute<void>(
          builder: (_) => const OpdsScreen(),
        ),
      AppRoutes.sync => MaterialPageRoute<void>(
          builder: (_) => const SyncSettingsScreen(),
        ),
      _ => MaterialPageRoute<void>(
          builder: (_) => const LibraryScreen(),
        ),
    };
  }
}
