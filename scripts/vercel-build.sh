#!/usr/bin/env bash
# Builds the web app against the deployed API (set API_BASE_URL in Vercel project settings).
set -euo pipefail
: "${API_BASE_URL:?Set API_BASE_URL in Vercel, e.g. https://employee-management-api.onrender.com/api}"

build() {
  flutter-sdk/bin/flutter build web --release --dart-define=API_BASE_URL="$API_BASE_URL"
}

# The asset bundler occasionally emits an empty fonts folder; rebuild once if so.
build
if [ ! -f build/web/assets/assets/fonts/PlusJakartaSans-400.ttf ]; then
  echo "Font assets missing, rebuilding once..."
  build
fi
test -f build/web/assets/assets/fonts/PlusJakartaSans-400.ttf || { echo "Font assets still missing"; exit 1; }
