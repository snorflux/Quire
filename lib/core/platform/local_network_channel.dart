import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Requests Android 17+ (`ACCESS_LOCAL_NETWORK`) runtime permission when
/// connecting to LAN hosts such as local Calibre or WebDAV servers.
class LocalNetworkChannel {
  LocalNetworkChannel._();

  static const MethodChannel _channel =
      MethodChannel('dev.sunreader/local_network');

  static bool isLocalNetworkHost(String host) {
    final normalized = host.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    if (normalized == 'localhost' ||
        normalized == '127.0.0.1' ||
        normalized == '::1') {
      return false;
    }
    if (normalized.endsWith('.local') ||
        normalized.endsWith('.lan') ||
        !normalized.contains('.')) {
      return true;
    }
    final parts = normalized.split('.');
    if (parts.length == 4) {
      final a = int.tryParse(parts[0]);
      final b = int.tryParse(parts[1]);
      if (a != null && b != null) {
        if (a == 10) return true;
        if (a == 172 && b >= 16 && b <= 31) return true;
        if (a == 192 && b == 168) return true;
        if (a == 169 && b == 254) return true;
      }
    }
    // IPv6 ULA / link-local
    if (normalized.startsWith('fe80:') ||
        normalized.startsWith('fc') ||
        normalized.startsWith('fd')) {
      return true;
    }
    return false;
  }

  static Future<bool> ensureAccessForUri(Uri uri) async {
    if (kIsWeb || !Platform.isAndroid || !isLocalNetworkHost(uri.host)) {
      return true;
    }
    try {
      final granted = await _channel.invokeMethod<bool>('ensureAccess');
      return granted ?? true;
    } on MissingPluginException {
      return true;
    }
  }
}
