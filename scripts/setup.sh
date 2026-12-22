#!/usr/bin/env bash
#
# One-command setup for macOS:
#   - installs XcodeGen with Homebrew if missing
#   - fetches zsign + OpenSSL.xcframework
#   - generates Signer.xcodeproj and opens it in Xcode
#
# Usage: ./scripts/setup.sh
#
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    echo "==> Installing XcodeGen with Homebrew ..."
    brew install xcodegen
  else
    echo "Homebrew is not installed."
    echo "Install it from https://brew.sh then run this script again,"
    echo "or install XcodeGen manually: https://github.com/yonaskolb/XcodeGen"
    exit 1
  fi
fi

./scripts/bootstrap.sh
xcodegen generate

echo ""
echo "==> Opening Signer.xcodeproj ..."
open Signer.xcodeproj
echo "In Xcode: select your Team, set a unique Bundle Identifier, then press Run (Command-R)."
