import 'package:material_ui/material_ui.dart';

import 'sun_reader_theme.dart';

export 'sun_reader_theme.dart';

class AppTheme {
  static ThemeData light({bool eInkMode = false}) =>
      eInkMode ? SunReaderTheme.eInk(dark: false) : SunReaderTheme.paper();

  static ThemeData dark({bool eInkMode = false}) =>
      eInkMode ? SunReaderTheme.eInk(dark: true) : SunReaderTheme.night();
}
