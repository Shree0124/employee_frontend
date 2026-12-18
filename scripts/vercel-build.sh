#!/usr/bin/env bash
# Builds the web app. Release builds call the Render API (lib/config.dart);
# set API_BASE_URL in Vercel only to point at a different backend.
set -euo pipefail
DEFINES=()
if [ -n "${API_BASE_URL:-}" ]; then
  DEFINES+=(--dart-define=API_BASE_URL="$API_BASE_URL")
  echo "Using API_BASE_URL=$API_BASE_URL"
fi

build() {
  flutter-sdk/bin/flutter build web --release "${DEFINES[@]}"
}

# The asset bundler occasionally emits an empty fonts folder; rebuild once if so.
build
if [ ! -f build/web/assets/assets/fonts/PlusJakartaSans-400.ttf ]; then
  echo "Font assets missing, rebuilding once..."
  build
fi
test -f build/web/assets/assets/fonts/PlusJakartaSans-400.ttf || { echo "Font assets still missing"; exit 1; }
