#!/usr/bin/env bash
set -euo pipefail

api_url="${1:-https://api.example.invalid}"
case "$api_url" in
  https://*) ;;
  *) echo 'The iOS build requires an HTTPS API URL.' >&2; exit 2 ;;
esac

cd "$(dirname "$0")/../app"
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test
flutter build ios --debug --simulator --no-codesign \
  --dart-define="API_BASE_URL=$api_url"
