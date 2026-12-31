#!/usr/bin/env sh
# Installs Pulse (Pulse.app + `pulse` CLI symlink) on macOS arm64 from GitHub Releases.
#
#   curl -fsSL https://raw.githubusercontent.com/Abdullah73k/pulse/main/scripts/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/Abdullah73k/pulse/main/scripts/install.sh | sh -s -- --dry-run
#   curl -fsSL https://raw.githubusercontent.com/Abdullah73k/pulse/main/scripts/install.sh | sh -s -- --uninstall
#
# Options:
#   --dir DIR           Directory for `pulse` CLI symlink (default: $HOME/.local/bin)
#   --applications DIR  Directory for Pulse.app (default: /Applications, or $HOME/Applications)
#   --version VER       Release version to install (e.g. 0.1.0 or v0.1.0; default: latest release)
#   --base-url URL      Override release asset base URL (https:// or file:// mirror/dir)
#   --dry-run           Print the verified install plan without downloading or modifying files
#   --uninstall         Remove installed Pulse.app, CLI symlink, and install receipt
set -eu

REPO="${PULSE_REPO:-Abdullah73k/pulse}"
BUNDLE_ID="com.pulse.synth"
INSTALL_DIR="${PULSE_INSTALL_DIR:-$HOME/.local/bin}"
APPLICATIONS_DIR="${PULSE_APPLICATIONS:-}"
VERSION="${PULSE_VERSION:-}"
BASE_URL="${PULSE_RELEASE_URL:-}"
DRY_RUN=0
UNINSTALL=0

fail() {
  echo "pulse-install: $*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: install.sh [options]

Options:
  --dir DIR           Directory for the `pulse` CLI symlink (default: ~/.local/bin)
  --applications DIR  Directory for Pulse.app (default: /Applications or ~/Applications)
  --version VER       Version to install (default: latest GitHub release)
  --base-url URL      Override download base URL (https:// or file://)
  --dry-run           Show planned URLs and target paths without changing the system
  --uninstall         Remove Pulse.app, CLI symlink, and install receipt
  -h, --help          Show this help message
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dir)
      [ $# -ge 2 ] || fail "--dir requires a directory"
      INSTALL_DIR="$2"
      shift 2
      ;;
    --applications)
      [ $# -ge 2 ] || fail "--applications requires a directory"
      APPLICATIONS_DIR="$2"
      shift 2
      ;;
    --version)
      [ $# -ge 2 ] || fail "--version requires a version"
      VERSION="$2"
      shift 2
      ;;
    --base-url)
      [ $# -ge 2 ] || fail "--base-url requires a URL"
      BASE_URL="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --uninstall|uninstall)
      UNINSTALL=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      fail "unknown option '$1' (try --help)"
      ;;
  esac
done

[ "$(uname -s)" = "Darwin" ] || fail "Pulse desktop currently supports macOS arm64 only (got $(uname -s))"
[ "$(uname -m)" = "arm64" ] || fail "Pulse desktop requires Apple Silicon macOS arm64 (got $(uname -m))"

if [ -z "$APPLICATIONS_DIR" ]; then
  if [ -d "/Applications" ] && [ -w "/Applications" ]; then
    APPLICATIONS_DIR="/Applications"
  else
    APPLICATIONS_DIR="$HOME/Applications"
  fi
fi

DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/pulse"
RECEIPT="$DATA_DIR/install.json"
APP_DEST="$APPLICATIONS_DIR/Pulse.app"
CLI_DEST="$INSTALL_DIR/pulse"

bundle_id_of() {
  /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$1/Contents/Info.plist" 2>/dev/null || true
}

sha256_of() {
  shasum -a 256 "$1" | awk '{ print $1 }'
}

if [ "$UNINSTALL" = "1" ]; then
  if [ "$DRY_RUN" = "1" ]; then
    echo "dry-run uninstall:"
    echo "  cli:     $CLI_DEST"
    echo "  app:     $APP_DEST"
    echo "  receipt: $RECEIPT"
    exit 0
  fi
  if [ -L "$CLI_DEST" ]; then
    rm -f "$CLI_DEST"
    echo "Removed $CLI_DEST"
  fi
  if [ -d "$APP_DEST" ]; then
    cur_id="$(bundle_id_of "$APP_DEST")"
    [ "$cur_id" = "$BUNDLE_ID" ] || fail "refusing to remove $APP_DEST: unexpected bundle id '$cur_id'"
    rm -rf "$APP_DEST"
    echo "Removed $APP_DEST"
  fi
  rm -f "$RECEIPT"
  echo "Uninstalled Pulse."
  exit 0
fi

resolve_latest_version() {
  api_url="https://api.github.com/repos/$REPO/releases/latest"
  tag="$(curl -fsSL -H 'Accept: application/vnd.github+json' "$api_url" 2>/dev/null \
    | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
    | head -n 1 || true)"
  printf '%s' "$tag"
}

VERSION_NOTE=""
if [ -z "$VERSION" ]; then
  resolved="$(resolve_latest_version)"
  if [ -n "$resolved" ]; then
    VERSION="$resolved"
  elif [ "$DRY_RUN" = "1" ]; then
    if [ -f "VERSION" ]; then
      VERSION="$(tr -d '[:space:]' < VERSION)"
    else
      VERSION="0.1.0"
    fi
    VERSION_NOTE=" (no published GitHub release yet; previewing v$VERSION)"
  else
    fail "no published release found at https://github.com/$REPO/releases (pass --version VER or --base-url URL)"
  fi
fi

VERSION="${VERSION#v}"
printf '%s' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$' \
  || fail "invalid SemVer version '$VERSION'"

TAG="v$VERSION"
ARCHIVE="Pulse-$VERSION-macos-arm64.tar.gz"
if [ -n "$BASE_URL" ]; then
  BASE_URL="${BASE_URL%/}"
else
  BASE_URL="https://github.com/$REPO/releases/download/$TAG"
fi
ARCHIVE_URL="$BASE_URL/$ARCHIVE"
SUMS_URL="$BASE_URL/SHA256SUMS.txt"

if [ "$DRY_RUN" = "1" ]; then
  echo "Pulse macOS arm64 install plan (dry-run)$VERSION_NOTE:"
  echo "  version:      $VERSION ($TAG)"
  echo "  archive:      $ARCHIVE_URL"
  echo "  checksums:    $SUMS_URL"
  echo "  app bundle:   $APP_DEST ($BUNDLE_ID)"
  echo "  cli symlink:  $CLI_DEST -> $APP_DEST/Contents/MacOS/Pulse"
  echo "  receipt:      $RECEIPT"
  exit 0
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pulse-install.XXXXXX")"
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "Downloading Pulse $VERSION for macOS arm64..."
curl -fsSL --retry 3 --retry-delay 2 "$SUMS_URL" -o "$TMP_DIR/SHA256SUMS.txt" \
  || fail "failed to download $SUMS_URL"
curl -fsSL --retry 3 --retry-delay 2 "$ARCHIVE_URL" -o "$TMP_DIR/$ARCHIVE" \
  || fail "failed to download $ARCHIVE_URL"

EXPECTED_SHA="$(awk -v f="$ARCHIVE" '$2 == f || $2 == ("*" f) { print tolower($1); exit }' "$TMP_DIR/SHA256SUMS.txt")"
printf '%s' "$EXPECTED_SHA" | grep -Eq '^[0-9a-f]{64}$' \
  || fail "SHA256SUMS.txt does not contain a valid SHA-256 entry for $ARCHIVE"

ACTUAL_SHA="$(sha256_of "$TMP_DIR/$ARCHIVE")"
[ "$ACTUAL_SHA" = "$EXPECTED_SHA" ] \
  || fail "checksum mismatch for $ARCHIVE (expected $EXPECTED_SHA, got $ACTUAL_SHA)"
echo "Verified SHA-256 checksum ($ACTUAL_SHA)."

mkdir -p "$TMP_DIR/extract"
tar --no-same-owner --no-same-permissions -xzf "$TMP_DIR/$ARCHIVE" -C "$TMP_DIR/extract" \
  || fail "failed to extract $ARCHIVE"

STAGED_APP="$TMP_DIR/extract/Pulse.app"
[ -d "$STAGED_APP" ] && [ ! -L "$STAGED_APP" ] \
  || fail "archive did not contain a regular Pulse.app directory"
[ -x "$STAGED_APP/Contents/MacOS/Pulse" ] \
  || fail "Pulse.app is missing executable Contents/MacOS/Pulse"
[ "$(bundle_id_of "$STAGED_APP")" = "$BUNDLE_ID" ] \
  || fail "Pulse.app has unexpected CFBundleIdentifier"
codesign --verify --deep --strict "$STAGED_APP" \
  || fail "Pulse.app code signature failed verification"

if [ -e "$APP_DEST" ]; then
  [ "$(bundle_id_of "$APP_DEST")" = "$BUNDLE_ID" ] \
    || fail "refusing to overwrite $APP_DEST: not a Pulse bundle ($BUNDLE_ID)"
fi

mkdir -p "$APPLICATIONS_DIR" "$INSTALL_DIR" "$DATA_DIR"

INSTALL_STAGE="$APPLICATIONS_DIR/.Pulse.app.installing.$$"
rm -rf "$INSTALL_STAGE"
/usr/bin/ditto "$STAGED_APP" "$INSTALL_STAGE"
rm -rf "$APP_DEST"
mv "$INSTALL_STAGE" "$APP_DEST"

ln -sfn "$APP_DEST/Contents/MacOS/Pulse" "$CLI_DEST"

APPS_REAL="$(CDPATH='' cd -- "$APPLICATIONS_DIR" && pwd -P)"
CLI_REAL="$(CDPATH='' cd -- "$INSTALL_DIR" && pwd -P)"
printf '{"app":"pulse","version":"%s","bundle":"%s/Pulse.app","cli":"%s/pulse","method":"direct"}\n' \
  "$VERSION" "$APPS_REAL" "$CLI_REAL" > "$RECEIPT.tmp"
mv -f "$RECEIPT.tmp" "$RECEIPT"

echo "Installed $("$CLI_DEST" --version) to $APP_DEST and $CLI_DEST"
case ":${PATH:-}:" in
  *":$INSTALL_DIR:"*) ;;
  *)
    echo "Add $INSTALL_DIR to your PATH to run pulse from any terminal:"
    echo "  export PATH=\"$INSTALL_DIR:\$PATH\""
    ;;
esac
