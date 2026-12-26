#!/usr/bin/env bash
# Adds the 21 Twilight wallpapers, so you can pick them in Settings > Appearance.
# It doesn't change your current wallpaper. Safe to run again.
#
# Options:
#   --remove   Delete the wallpapers this added
set -euo pipefail

REPO_URL="${DARKTEXT_URL:-https://raw.githubusercontent.com/Soloredis/Gnome-Twilight-Yaru-Theme/main}"

# Everything runs inside main, so a download that gets cut off does nothing.
main() {

remove=no
for arg in "$@"; do
  case "$arg" in
    --remove) remove=yes ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

if [ "$(id -u)" -eq 0 ]; then
  echo "Run this as your normal user, not with sudo." >&2
  exit 1
fi

NAMES="crossing slants slats chevrons facets-dark facets-light
honeyfade honeycomb honeysteps hexagons
cubes blocks towers pyramids
islands archipelago terraces
arcs capsules scales orbs"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/backgrounds"

if [ "$remove" = yes ]; then
  # Go back to GNOME's default if one of these is in use, so the desktop isn't left blank.
  if command -v gsettings >/dev/null; then
    for key in picture-uri picture-uri-dark; do
      current="$(gsettings get org.gnome.desktop.background "$key" 2>/dev/null || true)"
      for name in $NAMES; do
        case "$current" in
          */backgrounds/twilight-"$name".jpg*) gsettings reset org.gnome.desktop.background "$key" ;;
        esac
      done
    done
  fi
  for name in $NAMES; do
    rm -f "$DEST/twilight-$name.jpg"
  done
  echo "The Twilight wallpapers are removed."
  exit 0
fi

HERE=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

# Collect everything first, so a failed download leaves nothing half done.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "Getting the wallpapers (about 21 MB)..."
for name in $NAMES; do
  file="twilight-$name.jpg"
  if [ -n "$HERE" ] && [ -f "$HERE/wallpapers/$file" ]; then
    cp "$HERE/wallpapers/$file" "$TMP/$file"
  elif ! curl -fsSL "$REPO_URL/wallpapers/$file" -o "$TMP/$file"; then
    echo "Couldn't download $file. Nothing was added. Check your connection and run this again." >&2
    exit 1
  fi
done

mkdir -p "$DEST"
for name in $NAMES; do
  install -m 644 "$TMP/twilight-$name.jpg" "$DEST/twilight-$name.jpg"
done

echo "Added 21 wallpapers. Pick one in Settings > Appearance."
}

main "$@"
