#!/usr/bin/env bash
# Adds the 21 Twilight wallpapers, so you can pick them in Settings > Appearance.
# It doesn't change your current wallpaper unless you ask for the slideshow.
# Safe to run again.
#
# Options:
#   --slideshow   Also set up Wallpaper Slideshow (by andrew_z) to change them daily
#   --remove      Delete the wallpapers, and undo the slideshow if it was set up
set -euo pipefail

REPO_URL="${DARKTEXT_URL:-https://raw.githubusercontent.com/Soloredis/Gnome-Twilight-Yaru-Theme/main}"
EGO_URL="${EGO_URL:-https://extensions.gnome.org}"

# Everything runs inside main, so a download that gets cut off does nothing.
main() {

remove=no
slideshow=no
for arg in "$@"; do
  case "$arg" in
    --remove) remove=yes ;;
    --slideshow) slideshow=yes ;;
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

if [ "$slideshow" = yes ]; then
  for tool in curl dconf gnome-extensions gnome-shell; do
    if ! command -v "$tool" >/dev/null; then
      echo "Missing '$tool'. Install it and run this again." >&2
      exit 1
    fi
  done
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
echo "Added 21 wallpapers. You can pick one in Settings > Appearance."

[ "$slideshow" = yes ] || exit 0

# Download the extension from extensions.gnome.org, matched to this GNOME version.
download() {
  local version info path
  version="$(gnome-shell --version | grep -oE '[0-9]+' | head -n 1)"
  info="$(curl -fsSL "$EGO_URL/extension-info/?uuid=$UUID&shell_version=$version")" || return 1
  path="$(grep -oE '"download_url": *"[^"]+"' <<<"$info" | cut -d'"' -f4)" || return 1
  curl -fsSL "$EGO_URL$path" -o "$TMP/extension.zip" || return 1
  gnome-extensions install --force "$TMP/extension.zip" || return 1
}

echo
added=no
if [ -d "$UUID_DIR" ] || [ -d "/usr/share/gnome-shell/extensions/$UUID" ]; then
  echo "Wallpaper Slideshow is already installed."
elif download; then
  added=yes
  echo "Installed Wallpaper Slideshow."
else
  echo "Couldn't get Wallpaper Slideshow, so the slideshow wasn't set up. The wallpapers are still there." >&2
  exit 1
fi

# The slideshow gets a folder of its own, so it only uses these.
mkdir -p "$FOLDER"
for name in $NAMES; do
  install -m 644 "$TMP/twilight-$name.jpg" "$FOLDER/twilight-$name.jpg"
done

SETTINGS="$SLIDES/slideshow-queue-sort-type 'Random'
$SLIDES/slideshow-queue-reshuffle-on-complete true
$SLIDES/slideshow-slide-duration (24, 0, 0)
$SLIDES/slideshow-use-absolute-time-for-duration true
$SLIDES/slideshow-pause false
$BACKGROUND/picture-options 'zoom'
$SLIDES/slideshow-directory '$FOLDER'"

# Remember the old values once, so running this again doesn't overwrite them.
if [ ! -f "$BACKUP" ]; then
  mkdir -p "$STATE_DIR"
  : >"$STATE_DIR/notes"
  if [ "$added" = yes ]; then echo added >>"$STATE_DIR/notes"; fi
  case "$(read_list "$ENABLED")" in
    *"'$UUID'"*) if [ "$added" = no ]; then echo was-on >>"$STATE_DIR/notes"; fi ;;
  esac
  {
    while read -r key _; do
      old="$(dconf read "$key")"
      echo "$key ${old:-reset}"
    done <<<"$SETTINGS"
    for key in "$BACKGROUND/picture-uri" "$BACKGROUND/picture-uri-dark"; do
      old="$(dconf read "$key")"
      echo "$key ${old:-reset}"
    done
  } >"$BACKUP"
fi

# A queue saved for another folder would list pictures that aren't in this one.
if [ "$(dconf read "$SLIDES/slideshow-directory")" != "'$FOLDER'" ]; then
  for key in slideshow-queue slideshow-current-slide-index slideshow-current-wallpaper \
    slideshow-timer-remaining slideshow-time-of-slide-start; do
    dconf reset "$SLIDES/$key"
  done
fi
while read -r key value; do
  dconf write "$key" "$value"
done <<<"$SETTINGS"

# Turn it on, and take it off the list of extensions you've turned off, which wins.
list="$(read_list "$ENABLED")"
case "$list" in
  *"'$UUID'"*) ;;
  *) dconf write "$ENABLED" "[${list:+$list, }'$UUID']" ;;
esac
take_off "$DISABLED"

echo "The slideshow is set up: a new wallpaper every 24 hours, in random order."
echo "Log out and back in to start it."
}

main "$@"
