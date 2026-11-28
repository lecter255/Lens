#!/bin/bash
# Installs (or updates) Lens from the latest GitHub release.
#
#   curl -fsSL https://raw.githubusercontent.com/lecter255/spectacle/master/scripts/install.sh | bash
#
# Puts Lens.app in /Applications (or ~/Applications if /Applications isn't writable), then opens it.
# Set LENS_VERSION=0.1.0 to install a specific release instead of the latest one.
set -euo pipefail

repo="lecter255/spectacle"
app_name="Lens.app"
bundle_id="io.github.lecter255.Spectacle"

say() { printf '==> %s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || die "Lens only runs on macOS."

if [ -n "${LENS_VERSION:-}" ]; then
  url="https://github.com/$repo/releases/download/v${LENS_VERSION#v}/Lens.zip"
else
  url="https://github.com/$repo/releases/latest/download/Lens.zip"
fi

if [ -w /Applications ]; then
  dest="/Applications"
else
  dest="$HOME/Applications"
  mkdir -p "$dest"
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

say "Downloading Lens..."
curl -fL --progress-bar -o "$tmp/Lens.zip" "$url" || die "Download failed ($url)."

ditto -x -k "$tmp/Lens.zip" "$tmp" || die "Could not unzip the download."
[ -d "$tmp/$app_name" ] || die "The download did not contain $app_name."

updating=false
if [ -d "$dest/$app_name" ]; then
  updating=true
  if pgrep -xq Lens; then
    say "Quitting the running copy of Lens..."
    osascript -e "tell application id \"$bundle_id\" to quit" >/dev/null 2>&1 || true
    sleep 1
    pkill -x Lens 2>/dev/null || true
  fi
  rm -rf "$dest/$app_name"
fi

say "Installing to $dest/$app_name..."
ditto "$tmp/$app_name" "$dest/$app_name"
# Lens isn't notarized yet, so clear the quarantine flag in case anything set it.
xattr -dr com.apple.quarantine "$dest/$app_name" 2>/dev/null || true

if $updating; then
  # Each build has a new signature, so macOS stops honouring the old Accessibility permission.
  # Clear the stale entry so Lens asks again instead of silently doing nothing.
  tccutil reset Accessibility "$bundle_id" >/dev/null 2>&1 || true
fi

open "$dest/$app_name"

cat <<MSG

Lens is installed and running (look for its icon in the menu bar).

To move windows it needs Accessibility access:
  System Settings > Privacy & Security > Accessibility, then turn on Lens.
If Lens is already listed but shortcuts do nothing, remove it with the minus button and add it again.

To uninstall: quit Lens and delete $dest/$app_name
MSG
