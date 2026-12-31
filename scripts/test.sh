#!/usr/bin/env bash
# Run Blood unit tests across src/ and any workspace libs/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# shellcheck source=scripts/toolchain.sh
. "$ROOT/scripts/toolchain.sh"
if [ ! -x "$BLOOD" ]; then
  echo "test.sh: missing compiler ($BLOOD). Run ./scripts/install-toolchain.sh." >&2
  exit 1
fi
ensure_std_store
export BLOOD_TEST_TIMEOUT_MS="${BLOOD_TEST_TIMEOUT_MS:-60000}"
run_test() {
  if [ -n "${BLOOD_DB:-}" ]; then
    exec "$BLOOD" --db "$BLOOD_DB" --format=tty test "$@"
  else
    exec "$BLOOD" --format=tty test "$@"
  fi
}

if [ "$#" -gt 0 ]; then
  run_test "$@"
fi

TESTS=()
while IFS= read -r f; do
  TESTS+=("$f")
done < <(find src -name '*_tests.blood' -type f | sort)

if [ -d libs ]; then
  while IFS= read -r f; do
    TESTS+=("$f")
  done < <(find libs -name '*_tests.blood' -type f | sort)
fi

if [ "${#TESTS[@]}" -eq 0 ]; then
  echo "test.sh: no *_tests.blood files found" >&2
  exit 1
fi

run_test "${TESTS[@]}"
