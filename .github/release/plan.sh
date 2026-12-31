#!/usr/bin/env bash
# Validate a release tag against SemVer 2.0.0, VERSION, and required changelog/<ver>.md notes.
# Writes `tag`, `version`, `prerelease`, and `notes_file` to $GITHUB_OUTPUT (or stdout locally).
#
# Usage:
#   .github/release/plan.sh <tag>
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

TAG="${1:-${GITHUB_REF_NAME:-}}"
if [ -z "$TAG" ]; then
  echo "plan.sh: missing release tag (expected vX.Y.Z or vX.Y.Z-pre)" >&2
  exit 2
fi

SEMVER_RE='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-((0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)(\.(0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*))*))?$'
if ! printf '%s' "$TAG" | grep -Eq "$SEMVER_RE"; then
  echo "plan.sh: tag '$TAG' is not strict SemVer 2.0.0 (expected vMAJOR.MINOR.PATCH[-prerelease])" >&2
  exit 1
fi

VERSION="${TAG#v}"
BASE_VER="${VERSION%%-*}"
PRERELEASE="false"
if [ "$VERSION" != "$BASE_VER" ]; then
  PRERELEASE="true"
fi

if [ ! -f "$ROOT/VERSION" ]; then
  echo "plan.sh: missing root VERSION file" >&2
  exit 1
fi
REPO_VER="$(tr -d '[:space:]' < "$ROOT/VERSION")"

NOTES_FILE="changelog/${VERSION}.md"
if [ "$PRERELEASE" = "false" ]; then
  if [ "$REPO_VER" != "$VERSION" ]; then
    echo "plan.sh: VERSION file is '$REPO_VER' but stable release tag is '$TAG'" >&2
    exit 1
  fi
  if [ ! -f "$ROOT/$NOTES_FILE" ]; then
    echo "plan.sh: stable release $TAG requires release notes at $NOTES_FILE" >&2
    exit 1
  fi
  if [ -z "$(tr -d '[:space:]' < "$ROOT/$NOTES_FILE")" ]; then
    echo "plan.sh: release notes at $NOTES_FILE are empty" >&2
    exit 1
  fi
else
  if [ ! -f "$ROOT/$NOTES_FILE" ]; then
    NOTES_FILE="changelog/${BASE_VER}.md"
  fi
fi

emit() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "$1" >> "$GITHUB_OUTPUT"
  else
    echo "$1"
  fi
}

emit "tag=$TAG"
emit "version=$VERSION"
emit "prerelease=$PRERELEASE"
emit "notes_file=$NOTES_FILE"

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  echo "Planned Pulse release **$VERSION** (tag \`$TAG\`, prerelease=\`$PRERELEASE\`, notes=\`$NOTES_FILE\`)." >> "$GITHUB_STEP_SUMMARY"
fi
