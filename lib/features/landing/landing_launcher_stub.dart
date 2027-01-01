void openExternalUrl(String url) {
  // No-op in headless VM tests.
}

String currentBrowserPath() => '/';

void pushBrowserPath(String path) {}

void listenBrowserPopState(void Function() onPop) {}
