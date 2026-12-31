#!/usr/bin/env bash
# Render Pulse's Apple Liquid Glass AppIcon.icns using the pure-Blood SDF generator
# (tools/gen_icon.blood) plus macOS sips and iconutil. Zero external dependencies.
#
# Usage:
#   scripts/gen-icon.sh <out.icns> [out-1024.png]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/toolchain.sh
. "$ROOT/scripts/toolchain.sh"

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "usage: scripts/gen-icon.sh <out.icns> [out-1024.png]" >&2
  exit 2
fi

if [ "$(uname -s)" != "Darwin" ]; then
  echo "gen-icon.sh: macOS (sips + iconutil) is required to produce .icns bundles" >&2
  exit 1
fi

if [ ! -x "$BLOOD" ]; then
  echo "gen-icon.sh: missing compiler ($BLOOD). Run ./scripts/install-toolchain.sh." >&2
  exit 1
fi
ensure_std_store

OUT_ICNS="$1"
OUT_PNG="${2:-}"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/pulse-icon.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

MASTER_PNG="$WORK/AppIcon-1024.png"
ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"

run_blood run --release "$ROOT/tools/gen_icon.blood" -- "$MASTER_PNG" 1024

for size in 16 32 128 256 512; do
  for scale in 1 2; do
    px=$((size * scale))
    suffix=""
    if [ "$scale" -eq 2 ]; then
      suffix="@2x"
    fi
    target="$ICONSET/icon_${size}x${size}${suffix}.png"
    if [ "$px" -eq 1024 ]; then
      cp "$MASTER_PNG" "$target"
    else
      sips -z "$px" "$px" "$MASTER_PNG" --out "$target" >/dev/null
    fi
  done
done

mkdir -p "$(dirname "$OUT_ICNS")"
STAGE_ICNS="$WORK/AppIcon.icns"
iconutil -c icns "$ICONSET" -o "$STAGE_ICNS"
mv -f "$STAGE_ICNS" "$OUT_ICNS"

if [ -n "$OUT_PNG" ]; then
  mkdir -p "$(dirname "$OUT_PNG")"
  cp "$MASTER_PNG" "$OUT_PNG"
fi
