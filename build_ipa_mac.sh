# Build ONE.app on macOS and package an unsigned IPA.
# Requires Xcode (Command Line Tools or full Xcode).
set -euo pipefail

cd "$(dirname "$0")"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "xcodebuild not found. Install Xcode from the App Store, then retry."
  exit 1
fi

xcodebuild \
  -project ONE.xcodeproj \
  -scheme ONE \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP="build/Build/Products/Release-iphoneos/ONE.app"
if [ ! -d "$APP" ]; then
  echo "Build output not found: $APP"
  exit 1
fi

rm -rf Payload ONE-unsigned.ipa
mkdir -p Payload
cp -R "$APP" Payload/
/usr/bin/zip -qry ONE-unsigned.ipa Payload

echo "OK: $(pwd)/ONE-unsigned.ipa"
echo "Sign it with Sideloadly / AltStore using your Apple ID."
