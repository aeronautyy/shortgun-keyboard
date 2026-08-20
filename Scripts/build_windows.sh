#!/bin/bash
#
# Builds the Windows app and packages it for release.
#
#   ./Scripts/build_windows.sh              # win-x64
#   ./Scripts/build_windows.sh --arm64      # win-arm64
#   ./Scripts/build_windows.sh --both
#
# Runs on macOS, Linux or Windows — the .NET SDK cross-compiles Windows
# desktop binaries from any host. Output lands in dist/.
#
# Author: Adeel Ahsan — https://aeronautyy.com

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/Windows/ShotGunKeyboard.Windows/ShotGunKeyboard.Windows.csproj"
TESTS="$ROOT/Windows/ShotGunKeyboard.Tests/ShotGunKeyboard.Tests.csproj"
DIST="$ROOT/dist"
VERSION="1.0"

DOTNET="${DOTNET:-dotnet}"
command -v "$DOTNET" >/dev/null 2>&1 || DOTNET="$HOME/.dotnet/dotnet"
if ! command -v "$DOTNET" >/dev/null 2>&1; then
  echo "The .NET 8 SDK is required: https://dotnet.microsoft.com/download" >&2
  exit 1
fi
export DOTNET_CLI_TELEMETRY_OPTOUT=1

RIDS=("win-x64")
for arg in "${@:-}"; do
  case "$arg" in
    --arm64) RIDS=("win-arm64") ;;
    --both)  RIDS=("win-x64" "win-arm64") ;;
    "") ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

echo "==> Running shared-logic tests"
"$DOTNET" run --project "$TESTS" -c Release

mkdir -p "$DIST"

for rid in "${RIDS[@]}"; do
  echo "==> Publishing $rid"
  OUT="$ROOT/Windows/ShotGunKeyboard.Windows/publish/$rid"
  rm -rf "$OUT"
  "$DOTNET" publish "$PROJECT" -c Release -r "$rid" -o "$OUT" --nologo -v quiet

  EXE="$OUT/ShotGunKeyboard.exe"
  [ -f "$EXE" ] || { echo "Publish produced no executable" >&2; exit 1; }

  # One file, everything inside it: the sound library and icon are embedded
  # resources, so there is nothing to install and nothing to lose.
  COUNT=$(find "$OUT" -type f | wc -l | tr -d ' ')
  [ "$COUNT" -eq 1 ] || echo "    note: $COUNT files in output, expected a single exe"

  NAME="ShotGun-Keyboard-$VERSION-windows-${rid#win-}"
  rm -f "$DIST/$NAME.zip"
  (cd "$OUT" && zip -q -9 "$DIST/$NAME.zip" ShotGunKeyboard.exe)

  SIZE=$(( $(wc -c < "$EXE") / 1024 / 1024 ))
  echo "    $NAME.zip  (exe ${SIZE} MB)"
done

cd "$DIST"
shasum -a 256 ShotGun-Keyboard-*.zip ShotGun-Keyboard-*.dmg 2>/dev/null > SHA256SUMS || \
  shasum -a 256 ShotGun-Keyboard-*.zip > SHA256SUMS

echo
echo "==> Done — files in dist/"
ls -lh "$DIST" | tail -n +2 | awk '{printf "    %-46s %s\n", $9, $5}'

cat <<'NOTE'

The Windows build is unsigned. SmartScreen will show "Windows protected your
PC" on first run until the executable is signed with a code-signing
certificate, or until enough people have run it to build reputation. Users can
proceed with "More info" > "Run anyway".
NOTE
