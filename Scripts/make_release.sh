#!/bin/bash
#
# Produces the files you upload to a website or attach to a GitHub release:
#
#   dist/ShotGun-Keyboard-<version>.dmg    drag-to-Applications disk image
#   dist/ShotGun-Keyboard-<version>.zip    same app, zipped
#   dist/SHA256SUMS                        checksums
#
#   ./Scripts/make_release.sh              build + package
#   ./Scripts/make_release.sh --notarize   …and notarise with Apple
#
# Notarisation needs a paid Apple Developer Program membership, a "Developer ID
# Application" certificate, and credentials stored once with:
#
#   xcrun notarytool store-credentials ShotGunKeyboard \
#       --apple-id you@example.com --team-id XXXXXXXXXX --password <app-specific-password>
#
# Without it the app still runs, but everyone who downloads it has to
# right-click > Open the first time to get past Gatekeeper.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/ShotGunKeyboard.xcodeproj"
SCHEME="ShotGunKeyboard"
APP_NAME="ShotGun Keyboard.app"
VOLUME_NAME="ShotGun Keyboard"
DERIVED="$ROOT/build/DerivedData"
DIST="$ROOT/dist"
KEYCHAIN_PROFILE="${NOTARY_PROFILE:-ShotGunKeyboard}"

NOTARIZE=false
for arg in "${@:-}"; do
  case "$arg" in
    --notarize) NOTARIZE=true ;;
    "") ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$ROOT/ShotGunKeyboard/Info.plist" 2>/dev/null || echo "1.0")
if [[ "$VERSION" == *'$'* ]]; then
  VERSION=$(grep -m1 'MARKETING_VERSION = ' "$PROJECT/project.pbxproj" | sed 's/.*= *//; s/;//')
fi
BASENAME="ShotGun-Keyboard-$VERSION"

echo "==> ShotGun Keyboard $VERSION"

# ---------------------------------------------------------------- build

echo "==> Building Release"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -derivedDataPath "$DERIVED" clean build 2>&1 | grep -E "error:|BUILD" || true

APP="$DERIVED/Build/Products/Release/$APP_NAME"
[ -d "$APP" ] || { echo "Build failed: $APP not found" >&2; exit 1; }

# ------------------------------------------------- re-sign for distribution

# A "Developer ID Application" certificate is the only kind Gatekeeper accepts
# for software downloaded from the web. If one is installed, use it regardless
# of what the project was generated with.
DEVID=$(security find-identity -v -p codesigning 2>/dev/null \
        | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)

if [ -n "$DEVID" ]; then
  echo "==> Re-signing with: $DEVID"
  codesign --force --deep --options runtime --timestamp \
           --entitlements "$ROOT/ShotGunKeyboard/ShotGunKeyboard.entitlements" \
           -s "$DEVID" "$APP"
else
  echo "==> No Developer ID certificate found."
  echo "    Packaging with the build's existing signature:"
  # Note the trailing `|| true`: a certificate-signed app prints
  # "Signature size=NNNN" rather than "Signature=adhoc", so an unmatched grep
  # must not abort the script under `set -e`.
  codesign -dvv "$APP" 2>&1 | grep -E '^(Authority|Signature)' | head -2 | sed 's/^/    /' || true
  echo "    Downloads will be blocked by Gatekeeper until the user right-clicks > Open."
  NOTARIZE=false
fi

codesign --verify --deep --strict "$APP" && echo "==> Signature verifies"

# ---------------------------------------------------------------- package

rm -rf "$DIST" && mkdir -p "$DIST"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"     # the drag-to-install target

echo "==> Building disk image"
hdiutil create -quiet -srcfolder "$STAGE" -volname "$VOLUME_NAME" \
  -fs HFS+ -format UDZO -imagekey zlib-level=9 "$DIST/$BASENAME.dmg"

echo "==> Building zip"
ditto -c -k --keepParent --sequesterRsrc "$APP" "$DIST/$BASENAME.zip"

# -------------------------------------------------------------- notarise

if $NOTARIZE; then
  echo "==> Submitting to Apple for notarisation (this takes a few minutes)"
  xcrun notarytool submit "$DIST/$BASENAME.dmg" \
    --keychain-profile "$KEYCHAIN_PROFILE" --wait
  echo "==> Stapling"
  xcrun stapler staple "$DIST/$BASENAME.dmg"
  xcrun stapler validate "$DIST/$BASENAME.dmg"
fi

# ------------------------------------------------------------ checksums

cd "$DIST"
shasum -a 256 "$BASENAME.dmg" "$BASENAME.zip" > SHA256SUMS

echo
echo "==> Done — files in dist/"
ls -lh "$DIST" | tail -n +2 | awk '{printf "    %-40s %s\n", $9, $5}'
echo
echo "Gatekeeper verdict for the packaged app:"
spctl -a -vvv -t exec "$APP" 2>&1 | sed 's/^/    /'
