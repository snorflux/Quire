import 'dart:async';

import 'package:flutter/services.dart';

/// Receives files opened via OS share sheet or "Open With" intents.
class ShareIntentChannel {
  ShareIntentChannel({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _method = methodChannel ?? const MethodChannel('dev.sunreader/share_intent'),
        _events = eventChannel ?? const EventChannel('dev.sunreader/share_intent_events');

  final MethodChannel _method;
  final EventChannel _events;

  Future<List<String>> consumeInitialFiles() async {
    final res = await _method.invokeListMethod<String>('consumeInitialFiles');
    return res ?? const [];
  }

  Stream<List<String>> get incomingFiles {
    return _events.receiveBroadcastStream().map((event) {
      if (event is List) return event.whereType<String>().toList(growable: false);
      return const <String>[];
    });
  }
}
