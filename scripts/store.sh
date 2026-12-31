#!/usr/bin/env bash
# Shared Blood store wrapper for check, lint, dead-code, callers, show, and tests.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# shellcheck source=scripts/toolchain.sh
. "$ROOT/scripts/toolchain.sh"
if [ ! -x "$BLOOD" ]; then
  echo "store.sh: missing compiler ($BLOOD). Run ./scripts/install-toolchain.sh." >&2
  exit 1
fi
ensure_std_store
b() {
  if [ -n "${BLOOD_DB:-}" ]; then
    run_blood --db "$BLOOD_DB" "$@"
  else
    run_blood "$@"
  fi
}

verb="${1:-help}"
if [ "$#" -gt 0 ]; then shift; fi
case "$verb" in
  dead)    b lint --dead --entry pulse.main src/ "$@" ;;
  callers) b show --callers "$@" ;;
  tests)   b test --list "$@" ;;
  edit)    b check "$@" ;;
  status)  b --version; b map --deps "$@" ;;
  test)    if [ "$#" -eq 0 ]; then exec "$ROOT/scripts/test.sh"; else b test "$@"; fi ;;
  lint)    if [ "$#" -eq 0 ]; then b lint; else b lint "$@"; fi ;;
  -h|--help|help) b --help ;;
  *)       b "$verb" "$@" ;;
esac
