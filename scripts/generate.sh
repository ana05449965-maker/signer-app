#!/usr/bin/env bash
#
# Generates Signer.xcodeproj with XcodeGen.
# Requirements: macOS, Xcode 15+, XcodeGen (brew install xcodegen)
#
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen not found. Install it with: brew install xcodegen"
  exit 1
fi

./scripts/bootstrap.sh
xcodegen generate

echo ""
echo "Done -> Signer.xcodeproj"
echo "Next: open Signer.xcodeproj, set your Team + a unique bundle identifier,"
echo "      then build & run on a device registered in your certificate's profile."
