#!/usr/bin/env bash
set -euo pipefail

echo "==> Generating Xcode project via XcodeGen..."
xcodegen generate

echo "==> Building Release arm64 iOS application (unsigned, sideload-ready)..."
rm -rf build Payload AETHER-v7.6.2-iOS.ipa
xcodebuild \
  -project AETHER.xcodeproj \
  -scheme AETHER \
  -configuration Release \
  -sdk iphoneos \
  -arch arm64 \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="build/Build/Products/Release-iphoneos/AETHER.app"
if [ ! -d "$APP_PATH" ]; then
  echo "ERROR: $APP_PATH not found"
  exit 1
fi

echo "==> Verifying Mach-O ARM64 binary..."
file "$APP_PATH/AETHER"

echo "==> Packaging sideload-ready IPA (AltStore / SideStore / Sideloadly / ESign / Scarlet)..."
mkdir -p Payload
cp -R "$APP_PATH" Payload/AETHER.app
rm -rf Payload/AETHER.app/_CodeSignature
zip -qry AETHER-v7.6.2-iOS.ipa Payload
rm -rf Payload

ls -lh AETHER-v7.6.2-iOS.ipa
echo "==> Done: AETHER-v7.6.2-iOS.ipa"
