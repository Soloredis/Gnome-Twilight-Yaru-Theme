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

# An earlier version could also set up a slideshow. These are only here so --remove can undo it.
UUID=azwallpaper@azwallpaper.gitlab.com
UUID_DIR="$HOME/.local/share/gnome-shell/extensions/$UUID"
SLIDES=/org/gnome/shell/extensions/azwallpaper
BACKGROUND=/org/gnome/desktop/background
ENABLED=/org/gnome/shell/enabled-extensions
DISABLED=/org/gnome/shell/disabled-extensions
STATE_DIR="$HOME/.local/share/twilight-wallpapers"
BACKUP="$STATE_DIR/previous-settings"

pictures="$(xdg-user-dir PICTURES 2>/dev/null || true)"
if [ -z "$pictures" ] || [ "${pictures%/}" = "$HOME" ]; then
  pictures="$HOME/Pictures"
fi
FOLDER="$pictures/TwilightWallpapers"

# Is this setting pointing at one of these wallpapers?
is_ours() {
  local name
  for name in $NAMES; do
    case "$1" in
      */twilight-"$name".jpg*) return 0 ;;
    esac
  done
  return 1
}

# The names in one of GNOME's extension lists, without the brackets.
read_list() {
  local list
  list="$(dconf read "$1")"
  list="${list#@as }"
  list="${list#[}"
  echo "${list%]}"
}
take_off() {
  local list
  list="$(read_list "$1")"
  case "$list" in
    *"'$UUID'"*) ;;
    *) return 0 ;;
  esac
  list="$(sed "s/'$UUID'\(, \)\{0,1\}//; s/, $//" <<<"$list")"
  if [ -n "$list" ]; then
    dconf write "$1" "[$list]"
  else
    dconf reset "$1"
  fi
}

if [ "$remove" = yes ]; then
  if [ -f "$BACKUP" ]; then
    # Turn it off first, so it can't change the wallpaper again halfway through.
    grep -q '^was-on$' "$STATE_DIR/notes" || take_off "$ENABLED"
    sleep 1
    while read -r key value; do
      [ -n "$key" ] || continue
      # If you've since picked a wallpaper of your own, keep it.
      case "$key" in
        */picture-uri*) is_ours "$(dconf read "$key")" || continue ;;
      esac
      if [ "$value" = reset ]; then
        dconf reset "$key"
      else
        dconf write "$key" "$value"
      fi
    done <"$BACKUP"
    if grep -q '^added$' "$STATE_DIR/notes"; then
      if [ -d "$UUID_DIR" ]; then
        gnome-extensions uninstall "$UUID" 2>/dev/null || rm -rf "${UUID_DIR:?}"
      fi
      dconf reset -f "$SLIDES/"
      take_off "$DISABLED"
    fi
    rm -f "$BACKUP" "$STATE_DIR/notes"
    rmdir "$STATE_DIR" 2>/dev/null || true
    echo "The slideshow is undone."
  fi
  # Go back to GNOME's default if one of these is still in use, so the desktop isn't left blank.
  if command -v dconf >/dev/null; then
    for key in picture-uri picture-uri-dark; do
      if is_ours "$(dconf read "$BACKGROUND/$key")"; then
        dconf reset "$BACKGROUND/$key"
      fi
    done
  fi
  for name in $NAMES; do
    rm -f "$DEST/twilight-$name.jpg" "$FOLDER/twilight-$name.jpg"
  done
  rmdir "$FOLDER" 2>/dev/null || true
  echo "The Twilight wallpapers are removed."
  exit 0
fi

HERE=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

# Collect everything first, so a failed download leaves nothing half done.
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP:?}"' EXIT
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
