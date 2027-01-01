import 'dart:js_interop';

@JS('window.open')
external void _windowOpen(JSString url, JSString target);

@JS('window.location.pathname')
external JSString get _locationPathname;

@JS('window.location.hash')
external JSString get _locationHash;

@JS('window.history.pushState')
external void _historyPushState(JSAny? data, JSString title, JSString url);

@JS('window.addEventListener')
external void _windowAddEventListener(JSString type, JSFunction listener);

void openExternalUrl(String url) {
  _windowOpen(url.toJS, '_blank'.toJS);
}

String currentBrowserPath() {
  final hash = _locationHash.toDart;
  if (hash.startsWith('#/')) {
    return hash.substring(1);
  }
  final path = _locationPathname.toDart;
  return path.isEmpty ? '/' : path;
}

void pushBrowserPath(String path) {
  if (currentBrowserPath() != path) {
    _historyPushState(null, ''.toJS, path.toJS);
  }
}

void listenBrowserPopState(void Function() onPop) {
  _windowAddEventListener(
    'popstate'.toJS,
    ((JSAny? _) => onPop()).toJS,
  );
}
