#!/bin/bash
#
# Builds ShotGun Keyboard and, optionally, installs it into /Applications.
#
#   ./Scripts/build_app.sh              # Release build into ./build
#   ./Scripts/build_app.sh --install    # …and copy to /Applications
#   ./Scripts/build_app.sh --run        # …and launch it
#
# Xcode is not required to be open; only the command line tools that ship with
# it are used.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/ShotGunKeyboard.xcodeproj"
SCHEME="ShotGunKeyboard"
CONFIG="Release"
DERIVED="$ROOT/build/DerivedData"
APP_NAME="ShotGun Keyboard.app"

INSTALL=false
RUN=false
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=true ;;
    --run)     RUN=true ;;
    --debug)   CONFIG="Debug" ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

echo "==> Building $SCHEME ($CONFIG)"
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -derivedDataPath "$DERIVED" \
  build | grep -E "error:|warning:|BUILD" || true

BUILT="$DERIVED/Build/Products/$CONFIG/$APP_NAME"
if [ ! -d "$BUILT" ]; then
  echo "Build failed: $BUILT not found" >&2
  exit 1
fi
echo "==> Built $BUILT"

if $INSTALL; then
  DEST="/Applications/$APP_NAME"
  if pgrep -f "$APP_NAME/Contents/MacOS" >/dev/null 2>&1; then
    echo "==> Quitting the running copy"
    osascript -e 'quit app "ShotGun Keyboard"' 2>/dev/null || true
    sleep 1
  fi
  echo "==> Installing to $DEST"
  rm -rf "$DEST"
  cp -R "$BUILT" "$DEST"
  BUILT="$DEST"
fi

if $RUN; then
  echo "==> Launching"
  open "$BUILT"
fi

cat <<'NOTE'

Reminder about permissions
--------------------------
macOS ties Accessibility / Input Monitoring approval to a specific *copy* of an
app and its code signature. After a rebuild you may need to remove the old entry
in System Settings > Privacy & Security and add it again. Installing to
/Applications and granting permission there is the stable path.
NOTE
