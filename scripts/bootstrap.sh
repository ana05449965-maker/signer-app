#!/usr/bin/env bash
#
# Fetches third-party sources needed to build Signer:
#   - zsign (MIT)        https://github.com/zhlynn/zsign
#   - OpenSSL.xcframework (Apache-2.0 style OpenSSL license, prebuilt by krzyzanowskim/OpenSSL)
#
# Usage: ./scripts/bootstrap.sh
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VENDOR="$ROOT/vendor"
ZSIGN_DIR="$VENDOR/zsign"
OPENSSL_DIR="$VENDOR/openssl"

# Pinned revision of zsign that matches the API used by Signer/Bridge/SignerBridge.mm
ZSIGN_REV="9299685bab7ef99827e06e5dfda93af747386590"
OPENSSL_URL="https://github.com/krzyzanowskim/OpenSSL/releases/download/4.1.1000/OpenSSL.xcframework.zip"

mkdir -p "$VENDOR"

if [ ! -d "$ZSIGN_DIR/.git" ]; then
  echo "==> Cloning zsign ..."
  git clone https://github.com/zhlynn/zsign.git "$ZSIGN_DIR"
fi
echo "==> Checking out zsign @ $ZSIGN_REV ..."
git -C "$ZSIGN_DIR" fetch --tags --quiet
git -C "$ZSIGN_DIR" checkout --quiet "$ZSIGN_REV"

if [ ! -d "$OPENSSL_DIR/OpenSSL.xcframework" ]; then
  echo "==> Downloading OpenSSL.xcframework (about 45 MB) ..."
  mkdir -p "$OPENSSL_DIR"
  curl -L --fail --retry 3 -o "$OPENSSL_DIR/OpenSSL.xcframework.zip" "$OPENSSL_URL"
  unzip -q -o "$OPENSSL_DIR/OpenSSL.xcframework.zip" -d "$OPENSSL_DIR"
  rm -f "$OPENSSL_DIR/OpenSSL.xcframework.zip"
fi

echo "==> Done."
echo "    zsign:   $ZSIGN_DIR"
echo "    OpenSSL: $OPENSSL_DIR/OpenSSL.xcframework"
