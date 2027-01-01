import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Injects custom `@font-face` rules, user CSS, and hardware-layer flags
/// into Readium's native WebViews.
class ReaderCssChannel {
  ReaderCssChannel({MethodChannel? methodChannel})
      : _method = methodChannel ?? const MethodChannel('dev.sunreader/reader_css');

  final MethodChannel _method;

  Future<void> injectUserStyle({
    required String css,
    String? fontFamily,
    String? fontFilePath,
  }) async {
    String? fontBase64;
    String? fontFormat;
    if (fontFilePath != null && fontFilePath.isNotEmpty) {
      final file = File(fontFilePath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        fontBase64 = base64Encode(bytes);
        fontFormat =
            p.extension(fontFilePath).toLowerCase() == '.otf' ? 'opentype' : 'truetype';
      }
    }

    try {
      await _method.invokeMethod<void>('injectCss', {
        'css': css,
        'fontFamily': fontFamily,
        'fontBase64': fontBase64,
        'fontFormat': fontFormat,
      });
    } on MissingPluginException {
      // Safe no-op in unit tests / unsupported embedders.
    }
  }

  Future<void> clearUserStyle() async {
    try {
      await _method.invokeMethod<void>('clearCss');
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  Future<bool> isHardwareAccelerationSupported() async {
    try {
      return await _method.invokeMethod<bool>('isHardwareAccelerationSupported') ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> setHardwareAcceleration({required bool enabled}) async {
    try {
      await _method.invokeMethod<void>(
        'setHardwareAcceleration',
        {'enabled': enabled},
      );
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  Future<void> setReaderEffectsConfig({
    required bool active,
    required String effect,
    required int paperColor,
    required bool isDark,
    required bool eInk,
    required bool scrollMode,
    required bool chromeVisible,
    required bool modalOpen,
    required bool hwAccel,
    int warmOverlayColor = 0,
    double dimAlpha = 0.0,
    int leftPx = 0,
    int topPx = 0,
    int widthPx = 0,
    int heightPx = 0,
  }) async {
    try {
      await _method.invokeMethod<void>('setReaderEffectsConfig', {
        'active': active,
        'effect': effect,
        'paperColor': paperColor,
        'isDark': isDark,
        'eInk': eInk,
        'scrollMode': scrollMode,
        'chromeVisible': chromeVisible,
        'modalOpen': modalOpen,
        'hwAccel': hwAccel,
        'warmOverlayColor': warmOverlayColor,
        'dimAlpha': dimAlpha,
        'leftPx': leftPx,
        'topPx': topPx,
        'widthPx': widthPx,
        'heightPx': heightPx,
      });
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  Future<bool> turnPage({required bool forward}) async {
    try {
      return await _method.invokeMethod<bool>(
            'turnPage',
            {'forward': forward},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    }
  }
}
