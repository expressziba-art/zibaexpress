#!/usr/bin/env bash
set -euo pipefail
cd "$CM_BUILD_DIR/$APP_DIR"
# Fail on API/auth errors; an empty successful response means no prior build.
latest="$(app-store-connect get-latest-testflight-build-number "$APP_STORE_APPLE_ID")"
latest="${latest:-0}"
[[ "$latest" =~ ^[0-9]+$ ]] || { echo 'Invalid TestFlight build number response'; exit 1; }
ci="${BUILD_NUMBER:-1}"
[[ "$ci" =~ ^[0-9]+$ ]] || exit 1
next=$((latest + 1))
if (( ci > next )); then next=$ci; fi
# Run only one build of each app at a time to avoid App Store numbering races.
flutter build ipa --release --build-number="$next" \
  --dart-define-from-file=config/ci.ios.json \
  --export-options-plist=/Users/builder/export_options.plist
