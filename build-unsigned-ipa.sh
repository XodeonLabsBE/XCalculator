#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$ROOT/XCalculator.xcodeproj"
DERIVED="$ROOT/build/DerivedData"
APP="$DERIVED/Build/Products/Release-iphoneos/XCalculator.app"

xcodebuild \
  -project "$PROJECT" \
  -scheme XCalculator \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  build

test -d "$APP"
EXECUTABLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist")
test -n "$EXECUTABLE"
test -f "$APP/$EXECUTABLE"

PACKAGE="$ROOT/build/unsigned-ipa"
mkdir -p "$PACKAGE/Payload"
rm -rf "$PACKAGE/Payload/XCalculator.app"
ditto "$APP" "$PACKAGE/Payload/XCalculator.app"
ditto -c -k --sequesterRsrc --keepParent "$PACKAGE/Payload" "$ROOT/build/XCalculator-unsigned.ipa"
echo "Created $ROOT/build/XCalculator-unsigned.ipa"
