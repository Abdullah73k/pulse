#!/usr/bin/env bash
# Single-binary atomic macOS .app bundle builder for Pulse.
#
# Builds `pulse.main` atomically via `.build/pulse.stage`, assembles `.build/Pulse.app`
# (or `.build/Pulse Dev.app` under `--dev` with an isolated bundle identifier), renders
# `Info.plist`, bundles `AppIcon.icns`, creates `.build/pulse` symlink, signs (ad-hoc
# when `--unsigned` or no Developer ID is set), verifies `plutil -lint` and
# `codesign --verify --deep --strict`, and checks `--version`.
#
# Usage:
#   scripts/build.sh [--release | --dev] [--unsigned] [--fast] [--version VER] [--build-number NUM]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

RELEASE_MODE=0
DEV_MODE=0
FAST_MODE=0
UNSIGNED="${PULSE_UNSIGNED:-0}"
VER_OVERRIDE="${PULSE_VERSION:-}"
BUILD_NUM_OVERRIDE="${PULSE_BUILD_NUMBER:-}"

while [ $# -gt 0 ]; do
  case "$1" in
    --release)  RELEASE_MODE=1; shift ;;
    --dev)      DEV_MODE=1; shift ;;
    --unsigned) UNSIGNED=1; shift ;;
    --fast)     FAST_MODE=1; shift ;;
    --version)
      if [ $# -lt 2 ]; then
        echo "build.sh: --version requires a value" >&2
        exit 2
      fi
      VER_OVERRIDE="$2"
      shift 2
      ;;
    --build-number)
      if [ $# -lt 2 ]; then
        echo "build.sh: --build-number requires a value" >&2
        exit 2
      fi
      BUILD_NUM_OVERRIDE="$2"
      shift 2
      ;;
    -h|--help)
      echo "usage: scripts/build.sh [--release | --dev] [--unsigned] [--fast] [--version VER] [--build-number NUM]"
      exit 0
      ;;
    *)
      echo "build.sh: unknown option '$1'" >&2
      exit 2
      ;;
  esac
done

if [ "$RELEASE_MODE" = "1" ] && [ "$DEV_MODE" = "1" ]; then
  echo "build.sh: --release and --dev are mutually exclusive" >&2
  exit 2
fi

if [ "$(uname -s)" != "Darwin" ]; then
  echo "build.sh: macOS .app bundling requires Darwin" >&2
  exit 1
fi

# shellcheck source=scripts/toolchain.sh
. "$ROOT/scripts/toolchain.sh"
if [ ! -x "$BLOOD" ]; then
  echo "build.sh: missing compiler ($BLOOD). Run ./scripts/install-toolchain.sh." >&2
  exit 1
fi
ensure_std_store

if [ "$FAST_MODE" != "1" ]; then
  "$ROOT/scripts/style-lint.sh"
fi

BASE_VER="0.1.0"
if [ -f "$ROOT/VERSION" ]; then
  BASE_VER="$(tr -d '[:space:]' < "$ROOT/VERSION")"
fi
BUNDLE_VER="${VER_OVERRIDE:-$BASE_VER}"
SHORT_VER="${BUNDLE_VER%%-*}"
if ! printf '%s' "$SHORT_VER" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
  echo "build.sh: invalid version '$BUNDLE_VER' (expected SemVer X.Y.Z[-pre])" >&2
  exit 2
fi
BUNDLE_BUILD="${BUILD_NUM_OVERRIDE:-$BUNDLE_VER}"
if ! printf '%s' "$BUNDLE_BUILD" | grep -Eq '^[0-9A-Za-z.-]{1,64}$'; then
  echo "build.sh: invalid build number '$BUNDLE_BUILD'" >&2
  exit 2
fi

EXEC_NAME="Pulse"
if [ "$DEV_MODE" = "1" ]; then
  APP_BUNDLE_DIR="Pulse Dev.app"
  BUNDLE_NAME="Pulse Dev"
  BUNDLE_DISPLAY_NAME="Pulse Dev"
  BUNDLE_ID="com.pulse.synth.dev"
  URL_SCHEME="pulse-dev"
  LINK_NAME="pulse-dev"
  BLOOD_PROFILE="--dev"
else
  APP_BUNDLE_DIR="Pulse.app"
  BUNDLE_NAME="Pulse"
  BUNDLE_DISPLAY_NAME="Pulse"
  BUNDLE_ID="com.pulse.synth"
  URL_SCHEME="pulse"
  LINK_NAME="pulse"
  BLOOD_PROFILE="--release"
fi

BUILD_DIR="$ROOT/.build"
APP="$BUILD_DIR/$APP_BUNDLE_DIR"
CONTENTS="$APP/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"
BIN="$MACOS_DIR/$EXEC_NAME"
STAGE_BIN="$BUILD_DIR/pulse.stage.$$"
LINK_BIN="$BUILD_DIR/$LINK_NAME"

mkdir -p "$BUILD_DIR" "$MACOS_DIR" "$RES_DIR"
trap 'rm -f "$STAGE_BIN" "$STAGE_BIN.publish.lock"' EXIT

# Atomic build into staging binary before swapping into the .app bundle.
if [ -n "${BLOOD_DB:-}" ]; then
  run_blood --db "$BLOOD_DB" build "$BLOOD_PROFILE" pulse.main -o "$STAGE_BIN"
else
  run_blood build "$BLOOD_PROFILE" pulse.main -o "$STAGE_BIN"
fi
chmod 755 "$STAGE_BIN"
mv -f "$STAGE_BIN" "$BIN"
rm -f "$BIN.publish.lock"

# Render Info.plist from assets/Info.plist.in and lint with plutil.
PLIST_TMP="$BUILD_DIR/Info.plist.tmp.$$"
sed \
  -e "s|@BUNDLE_ID@|$BUNDLE_ID|g" \
  -e "s|@BUNDLE_NAME@|$BUNDLE_NAME|g" \
  -e "s|@BUNDLE_DISPLAY_NAME@|$BUNDLE_DISPLAY_NAME|g" \
  -e "s|@EXEC_NAME@|$EXEC_NAME|g" \
  -e "s|@BUNDLE_SHORT_VERSION@|$SHORT_VER|g" \
  -e "s|@BUNDLE_VERSION@|$BUNDLE_BUILD|g" \
  -e "s|@URL_SCHEME@|$URL_SCHEME|g" \
  "$ROOT/assets/Info.plist.in" > "$PLIST_TMP"
mv -f "$PLIST_TMP" "$CONTENTS/Info.plist"
plutil -lint -s "$CONTENTS/Info.plist"

# Generate (or reuse cached) AppIcon.icns and copy bundle resources.
ICON_CACHE="$BUILD_DIR/AppIcon.icns"
if [ ! -f "$ICON_CACHE" ] || [ "$ROOT/tools/gen_icon.blood" -nt "$ICON_CACHE" ] || [ "$ROOT/scripts/gen-icon.sh" -nt "$ICON_CACHE" ]; then
  "$ROOT/scripts/gen-icon.sh" "$ICON_CACHE"
fi
cp "$ICON_CACHE" "$RES_DIR/AppIcon.icns"
cp "$ROOT/LICENSE" "$RES_DIR/LICENSE"

# Expose single-binary CLI symlink beside the bundle (.build/pulse -> Pulse.app/Contents/MacOS/Pulse).
if [ -e "$LINK_BIN" ] && [ ! -L "$LINK_BIN" ]; then
  rm -f "$LINK_BIN"
fi
ln -sfn "$APP_BUNDLE_DIR/Contents/MacOS/$EXEC_NAME" "$LINK_BIN"

# Code signing: Developer ID if supplied without --unsigned, otherwise ad-hoc (`-`).
SIGN_ID="-"
SIGN_ARGS=(--force --deep --timestamp=none)
if [ "$UNSIGNED" != "1" ] && [ -n "${PULSE_CODESIGN_ID:-}" ]; then
  SIGN_ID="$PULSE_CODESIGN_ID"
  SIGN_ARGS=(--force --deep --options runtime --timestamp)
fi
codesign "${SIGN_ARGS[@]}" \
  --entitlements "$ROOT/assets/Pulse.entitlements" \
  --sign "$SIGN_ID" \
  --identifier "$BUNDLE_ID" \
  "$APP"
codesign --verify --deep --strict "$APP"

# Verify built binary reports the expected version.
BUILT_VER="$("$LINK_BIN" --version)"
case "$BUILT_VER" in
  "pulse $SHORT_VER"|"pulse $SHORT_VER "*) ;;
  *)
    echo "build.sh: version mismatch: binary reports '$BUILT_VER', expected 'pulse $SHORT_VER'" >&2
    exit 1
    ;;
esac

echo "built $APP ($BUILT_VER, id=$BUNDLE_ID, sign=$SIGN_ID)"
ls -lh "$BIN"
