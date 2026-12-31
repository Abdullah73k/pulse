#!/usr/bin/env bash
# Write a canonical sorted SHA256SUMS.txt (`<64-hex>  <basename>`) and verify it back.
#
# Usage:
#   .github/release/write-checksums.sh <out-file> <artifact>...
set -euo pipefail

if [ $# -lt 2 ]; then
  echo "usage: write-checksums.sh <out-file> <artifact>..." >&2
  exit 2
fi

OUT_FILE="$1"
shift

sha_cmd() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{ print tolower($1) }'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{ print tolower($1) }'
  else
    echo "write-checksums.sh: neither shasum nor sha256sum found" >&2
    exit 1
  fi
}

OUT_DIR="$(dirname "$OUT_FILE")"
mkdir -p "$OUT_DIR"
TMP_OUT="$(mktemp "$OUT_DIR/.SHA256SUMS.XXXXXX")"
trap 'rm -f "$TMP_OUT"' EXIT

for file in "$@"; do
  [ -f "$file" ] || { echo "write-checksums.sh: missing artifact '$file'" >&2; exit 1; }
  base="$(basename "$file")"
  digest="$(sha_cmd "$file")"
  printf '%s  %s\n' "$digest" "$base" >> "$TMP_OUT"
done

LC_ALL=C sort -k2,2 "$TMP_OUT" > "$OUT_FILE"
rm -f "$TMP_OUT"

# Self-verify every generated entry from the artifacts' directory.
(
  cd "$OUT_DIR"
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -c "$(basename "$OUT_FILE")" >/dev/null
  else
    sha256sum -c "$(basename "$OUT_FILE")" >/dev/null
  fi
)
