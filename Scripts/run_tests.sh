#!/bin/bash
#
# Runs the functional test suite.
#
#   ./Scripts/run_tests.sh
#
# The app sources are compiled into a plain executable alongside the test's
# own entry point, so the checks run headlessly without needing an Xcode test
# target or a signed app bundle.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# The catalogue resolves sounds relative to the executable, so they have to sit
# next to the test binary.
cp -R "$ROOT/ShotGunKeyboard/Resources/Sounds" "$WORK/"

echo "==> Compiling"
SOURCES=(
  "$ROOT/ShotGunKeyboard/App/AppDelegate.swift"
  "$ROOT"/ShotGunKeyboard/Core/*.swift
  "$ROOT"/ShotGunKeyboard/Audio/*.swift
  "$ROOT"/ShotGunKeyboard/UI/*.swift
  "$ROOT/Tests/FunctionalTests/main.swift"
)
# ShotGunKeyboardApp.swift is excluded: its @main would clash with the test's
# own top-level entry point.
swiftc -O -o "$WORK/functional-tests" "${SOURCES[@]}"

echo "==> Running"
cd "$WORK"
./functional-tests
