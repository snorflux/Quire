import 'dart:async';

import 'package:flutter/services.dart';

enum HardwareKeyAction { volumeUp, volumeDown }

/// Platform-channel bridge for Android hardware volume-key page turns.
/// Returns `isSupported() == false` on iOS due to App Store restrictions.
class HardwareKeysChannel {
  HardwareKeysChannel({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _method = methodChannel ?? const MethodChannel('dev.sunreader/hardware_keys'),
        _events = eventChannel ?? const EventChannel('dev.sunreader/hardware_keys_events');

  final MethodChannel _method;
  final EventChannel _events;

  Future<bool> isSupported() async {
    return (await _method.invokeMethod<bool>('isSupported')) ?? false;
  }

  Future<bool> setVolumeKeyInterception({required bool enabled}) async {
    return (await _method.invokeMethod<bool>(
          'setVolumeKeyInterception',
          {'enabled': enabled},
        )) ??
        false;
  }

  Stream<HardwareKeyAction> get keyEvents {
    return _events.receiveBroadcastStream().map((event) {
      return switch (event) {
        'volume_up' => HardwareKeyAction.volumeUp,
        'volume_down' => HardwareKeyAction.volumeDown,
        _ => throw PlatformException(code: 'UNKNOWN_KEY', message: '$event'),
      };
    });
  }
}
