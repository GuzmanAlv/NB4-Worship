#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -f pubspec.yaml ]]; then
  mkdir -p build/web
  cp deploy/index.html assets/branding/nb4_worship.png build/web/
  exit 0
fi
if ! command -v flutter >/dev/null; then
  if [[ ! -x .flutter-sdk/bin/flutter ]]; then
    git clone --depth 1 --branch 3.44.4 https://github.com/flutter/flutter.git .flutter-sdk
  fi
  export PATH="$PWD/.flutter-sdk/bin:$PATH"
fi
flutter pub get
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
sed -i "s/nb4-COMMIT/nb4-$(git rev-parse --short HEAD)/" build/web/offline.js
cp build/web/offline.js build/web/flutter_service_worker.js
