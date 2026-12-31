#!/usr/bin/env bash
# Package Pulse.app into a distributable macOS arm64 tarball and SHA256SUMS.txt.
#
# Usage:
#   scripts/package-macos.sh [--skip-build] [--unsigned] [--version VER] [--out-dir DIR]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SKIP_BUILD=0
UNSIGNED=0
VERSION_ARG=""
OUT_DIR="$ROOT/.build/dist"

while [ $# -gt 0 ]; do
  case "$1" in
    --skip-build) SKIP_BUILD=1; shift ;;
    --unsigned)   UNSIGNED=1; shift ;;
    --version)
      if [ $# -lt 2 ]; then
        echo "package-macos.sh: --version requires a value" >&2
        exit 2
      fi
      VERSION_ARG="$2"
      shift 2
      ;;
    --out-dir)
      if [ $# -lt 2 ]; then
        echo "package-macos.sh: --out-dir requires a directory" >&2
        exit 2
      fi
      OUT_DIR="$2"
      shift 2
      ;;
    -h|--help)
      echo "usage: scripts/package-macos.sh [--skip-build] [--unsigned] [--version VER] [--out-dir DIR]"
      exit 0
      ;;
    *)
      echo "package-macos.sh: unknown option '$1'" >&2
      exit 2
      ;;
  esac
done

if [ "$(uname -s)" != "Darwin" ] || [ "$(uname -m)" != "arm64" ]; then
  echo "package-macos.sh: must run on macOS arm64" >&2
  exit 1
fi

VERSION="${VERSION_ARG:-$(tr -d '[:space:]' < "$ROOT/VERSION")}"
if ! printf '%s' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$'; then
  echo "package-macos.sh: invalid SemVer '$VERSION'" >&2
  exit 2
fi

if [ "$SKIP_BUILD" != "1" ]; then
  BUILD_ARGS=(--release --version "$VERSION")
  if [ "$UNSIGNED" = "1" ]; then
    BUILD_ARGS+=(--unsigned)
  fi
  "$ROOT/scripts/build.sh" "${BUILD_ARGS[@]}"
fi

APP="$ROOT/.build/Pulse.app"
if [ ! -d "$APP" ]; then
  echo "package-macos.sh: missing $APP (run scripts/build.sh --release first)" >&2
  exit 1
fi

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
if [ "$BUNDLE_ID" != "com.pulse.synth" ]; then
  echo "package-macos.sh: refusing to package unexpected bundle id '$BUNDLE_ID'" >&2
  exit 1
fi
plutil -lint -s "$APP/Contents/Info.plist"
codesign --verify --deep --strict "$APP"

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
WORK="$(mktemp -d "$OUT_DIR/.pulse-pkg.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

ARCHIVE="Pulse-${VERSION}-macos-arm64.tar.gz"
COPYFILE_DISABLE=1 tar --no-xattrs -C "$ROOT/.build" -czf "$WORK/$ARCHIVE" "Pulse.app"
mv -f "$WORK/$ARCHIVE" "$OUT_DIR/$ARCHIVE"

"$ROOT/.github/release/write-checksums.sh" "$OUT_DIR/SHA256SUMS.txt" "$OUT_DIR/$ARCHIVE"

echo "packaged $OUT_DIR/$ARCHIVE"
cat "$OUT_DIR/SHA256SUMS.txt"
