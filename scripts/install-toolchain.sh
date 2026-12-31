#!/usr/bin/env bash
# Download, SHA256-verify, and extract the pinned Blood toolchain archive from
# the official anomalyco/blood GitHub release into .toolchain/<ver> with its std-store.
#
# Usage:
#   scripts/install-toolchain.sh [macos-arm64|linux-x86_64|linux-arm64] [--dest ROOT_DIR] [--tarball FILE]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/toolchain.sh
. "$ROOT/scripts/toolchain.sh"

ARCH=""
DEST_ROOT="$ROOT"
LOCAL_TARBALL=""

while [ $# -gt 0 ]; do
  case "$1" in
    macos-arm64|linux-x86_64|linux-arm64)
      ARCH="$1"
      shift
      ;;
    --dest)
      [ $# -ge 2 ] || { echo "install-toolchain.sh: --dest requires a directory" >&2; exit 2; }
      DEST_ROOT="$2"
      shift 2
      ;;
    --tarball)
      [ $# -ge 2 ] || { echo "install-toolchain.sh: --tarball requires a file" >&2; exit 2; }
      LOCAL_TARBALL="$2"
      shift 2
      ;;
    *)
      echo "usage: scripts/install-toolchain.sh [macos-arm64|linux-x86_64|linux-arm64] [--dest DIR] [--tarball FILE]" >&2
      exit 2
      ;;
  esac
done

if [ -z "$ARCH" ]; then
  case "$(uname -s)/$(uname -m)" in
    Darwin/arm64)              ARCH="macos-arm64" ;;
    Linux/x86_64)              ARCH="linux-x86_64" ;;
    Linux/aarch64|Linux/arm64) ARCH="linux-arm64" ;;
    *)
      echo "install-toolchain.sh: unsupported host $(uname -s)/$(uname -m)" >&2
      exit 2
      ;;
  esac
fi

case "$ARCH" in
  macos-arm64)
    EXPECTED_SHA256="$BLOOD_MACOS_TAR_SHA256"
    TAR_NAME="blood-$BLOOD_TAG-$ARCH.tar.gz"
    ;;
  linux-x86_64)
    EXPECTED_SHA256="$BLOOD_LINUX_TAR_SHA256"
    TAR_NAME="blood-$BLOOD_TAG-$ARCH.tar.gz"
    ;;
  linux-arm64)
    EXPECTED_SHA256="$BLOOD_LINUX_ARM64_TAR_SHA256"
    TAR_NAME="blood-$BLOOD_TAG-$ARCH.tar.gz"
    ;;
esac

TAR_URL="https://github.com/anomalyco/blood/releases/download/v$BLOOD_TAG/$TAR_NAME"
TMP_BASE="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
mkdir -p "$TMP_BASE"
TMP_DL="$(mktemp -d "$TMP_BASE/pulse-tc.XXXXXX")"
stage=""
cleanup() {
  if [ -n "$stage" ] && [ -d "$stage" ]; then
    chmod -R u+w "$stage" 2>/dev/null || true
    rm -rf "$stage"
  fi
  rm -rf "$TMP_DL"
}
trap cleanup EXIT

TAR_PATH="$TMP_DL/$TAR_NAME"
if [ -n "$LOCAL_TARBALL" ]; then
  cp "$LOCAL_TARBALL" "$TAR_PATH"
else
  curl -fsSL --retry 3 --retry-delay 2 "$TAR_URL" -o "$TAR_PATH"
fi

if [ "$(uname -s)" = "Darwin" ]; then
  printf '%s  %s\n' "$EXPECTED_SHA256" "$TAR_PATH" | shasum -a 256 -c -
else
  printf '%s  %s\n' "$EXPECTED_SHA256" "$TAR_PATH" | sha256sum -c -
fi

TC_DIR="$DEST_ROOT/.toolchain/$BLOOD_TAG"
mkdir -p "$DEST_ROOT/.toolchain"
stage="$(mktemp -d "$DEST_ROOT/.toolchain/.install.XXXXXX")"
mkdir "$stage/current"
tar -xzf "$TAR_PATH" -C "$stage/current" blood std-store LICENSE UNICODE-LICENSE.txt
chmod +x "$stage/current/blood"
BLOOD_STD_STORE="$stage/current/std-store" ensure_std_store

if [ -e "$TC_DIR" ]; then
  mv "$TC_DIR" "$stage/previous"
fi
if ! mv "$stage/current" "$TC_DIR"; then
  if [ -e "$stage/previous" ]; then
    mv "$stage/previous" "$TC_DIR"
  fi
  exit 1
fi
echo "Installed Blood $BLOOD_TAG into $TC_DIR"
