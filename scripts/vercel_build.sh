#!/usr/bin/env bash
set -euo pipefail

if [ ! -d ".flutter-sdk" ]; then
  git clone --depth 1 --branch 3.50.4 https://github.com/flutter/flutter.git .flutter-sdk
fi

export PATH="$PWD/.flutter-sdk/bin:$PATH"
flutter config --no-analytics
flutter pub get
flutter build web --release --no-wasm-dry-run -t lib/web_landing_main.dart
