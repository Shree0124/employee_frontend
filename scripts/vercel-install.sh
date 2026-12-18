#!/usr/bin/env bash
# Vercel build image has no Flutter: fetch the same version used in development.
set -euo pipefail
FLUTTER_VERSION="${FLUTTER_VERSION:-3.47.5}"

command -v unzip >/dev/null || dnf install -y unzip xz which >/dev/null

if [ ! -x flutter-sdk/bin/flutter ]; then
  git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git flutter-sdk
fi
flutter-sdk/bin/flutter config --no-analytics --enable-web >/dev/null
flutter-sdk/bin/flutter --version
flutter-sdk/bin/flutter pub get
