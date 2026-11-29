#!/bin/bash
# Installs (or updates) Lens from the latest GitHub release.
#
#   curl -fsSL https://raw.githubusercontent.com/lecter255/Lens/master/scripts/install.sh | bash
#
# Puts Lens.app in /Applications (or ~/Applications if /Applications isn't writable), then opens it.
# Set LENS_VERSION=0.1.0 to install a specific release instead of the latest one.
set -euo pipefail

repo="lecter255/Lens"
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

# Ad-hoc signed builds (Lens 0.1.x) look like a new app to macOS on every update. Releases signed
# with Lens's own certificate keep the same identity, so their Accessibility permission carries over.
# Capture the output first: with pipefail, grep -q can make codesign die of SIGPIPE and the check fail.
is_adhoc() {
  local info
  info="$(codesign -dv "$1" 2>&1 || true)"
  case "$info" in
    *"Signature=adhoc"*) return 0 ;;
    *) return 1 ;;
  esac
}

updating=false
old_adhoc=false
if [ -d "$dest/$app_name" ]; then
  updating=true
  if is_adhoc "$dest/$app_name"; then old_adhoc=true; fi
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

needs_regrant=false
if $updating && { $old_adhoc || is_adhoc "$dest/$app_name"; }; then
  # The old permission was granted to a different signature, so macOS stops honouring it. Clear the
  # stale entry so Lens asks again instead of silently doing nothing. This happens once when moving
  # from an ad-hoc build to a signed one, and never between two signed releases.
  tccutil reset Accessibility "$bundle_id" >/dev/null 2>&1 || true
  needs_regrant=true
fi

open "$dest/$app_name"

if $updating && ! $needs_regrant; then
  cat <<MSG

Lens is updated and running. Its Accessibility permission carries over, so there's nothing else to do.
MSG
else
  cat <<MSG

Lens is installed and running (look for its icon in the menu bar).

To move windows it needs Accessibility access:
  System Settings > Privacy & Security > Accessibility, then turn on Lens.
If Lens is already listed but shortcuts do nothing, remove it with the minus button and add it again.
MSG
fi

cat <<MSG

To uninstall: quit Lens and delete $dest/$app_name
MSG
