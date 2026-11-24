#!/usr/bin/env bash
set -euo pipefail
cd "$CM_BUILD_DIR/$APP_DIR"
app="build/ios/iphoneos/Runner.app"
test -d "$app"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")" = "$BUNDLE_ID"
test "$(/usr/libexec/PlistBuddy -c 'Print :DTPlatformName' "$app/Info.plist")" = iphoneos
executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Info.plist")
test -x "$app/$executable"
xcrun lipo -verify_arch arm64 "$app/$executable"
test ! -d "$app/PlugIns"
if find "$app" -name embedded.mobileprovision | grep -q .; then
  echo 'Unexpected provisioning profile in unsigned artifact'; exit 1
fi
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/Payload" build/ios/ipa
ditto "$app" "$stage/Payload/Runner.app"
output="$PWD/build/ios/ipa/$IPA_NAME"
(cd "$stage" && /usr/bin/zip -qry --symlinks "$output" Payload)
python3 "$CM_BUILD_DIR/scripts/ci/validate_unsigned_ipa.py" "$output" "$BUNDLE_ID"
