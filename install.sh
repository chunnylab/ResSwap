#!/usr/bin/env bash
# install.sh — put ResSwap on PATH, add the menu entry, and add a desktop icon.
#
# Installs symlinks, not copies: `git pull` in this checkout updates the
# installed commands too. Re-running is safe.

set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
BIN="${XDG_BIN_HOME:-$HOME/.local/bin}"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/resswap"
CONFIG="$CONFIG_DIR/profiles.conf"
DESKTOP_DIR=$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")

NO_ICON=0
for arg in "$@"; do
  case "$arg" in
    --no-desktop-icon) NO_ICON=1 ;;
    -h|--help)
      echo "usage: $0 [--no-desktop-icon]"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

say() { printf '  %s\n' "$*"; }

echo
say "installing ResSwap from $REPO"

# --- commands ----------------------------------------------------------------
mkdir -p "$BIN"
for cmd in resswap resswap-gui resswap-menu; do
  chmod +x "$REPO/bin/$cmd"
  ln -sfn "$REPO/bin/$cmd" "$BIN/$cmd"
  say "linked $BIN/$cmd"
done

# --- application menu entry --------------------------------------------------
# Exec is written as an absolute path on purpose: a desktop session does not
# always inherit the same PATH as a login shell, and a menu entry that cannot
# find its own command fails silently with no error anywhere.
mkdir -p "$APPS"
sed -e "s|^Exec=.*|Exec=$BIN/resswap-gui|" \
    -e "s|^TryExec=.*|TryExec=$BIN/resswap-gui|" \
    "$REPO/share/applications/resswap.desktop" >"$APPS/resswap.desktop"
chmod +x "$APPS/resswap.desktop"
say "installed $APPS/resswap.desktop"

command -v update-desktop-database >/dev/null 2>&1 \
  && update-desktop-database "$APPS" 2>/dev/null || true

# --- desktop icon ------------------------------------------------------------
if [ "$NO_ICON" -eq 0 ] && [ -d "$DESKTOP_DIR" ]; then
  install -m 755 "$APPS/resswap.desktop" "$DESKTOP_DIR/resswap.desktop"
  # XFCE and GNOME each want their own "yes, this launcher is safe" marker
  gio set "$DESKTOP_DIR/resswap.desktop" metadata::trusted true 2>/dev/null || true
  say "added desktop icon in $DESKTOP_DIR"

  # A launcher you are replacing is invisible once it shares this one's name and
  # icon — you click the wrong one and conclude the new version does nothing.
  for other in "$DESKTOP_DIR"/*.desktop; do
    [ -e "$other" ] || continue
    [ "$other" = "$DESKTOP_DIR/resswap.desktop" ] && continue
    if grep -q '^Name=Display Resolution$' "$other" 2>/dev/null; then
      say ""
      say "warning: $(basename "$other") is also called \"Display Resolution\"."
      say "         Two identical-looking icons — delete that one, or you will"
      say "         not be able to tell which is which."
    fi
  done
fi

# --- config ------------------------------------------------------------------
mkdir -p "$CONFIG_DIR"
if [ -e "$CONFIG" ]; then
  say "kept existing config $CONFIG"
elif DISPLAY="${DISPLAY:-:0}" "$BIN/resswap" init >/dev/null 2>&1; then
  say "generated $CONFIG from the display you are on — open it and trim the list"
else
  cp "$REPO/share/profiles.example.conf" "$CONFIG"
  say "copied the example config to $CONFIG — EDIT IT, the profiles in it are samples"
fi

# --- PATH check --------------------------------------------------------------
case ":$PATH:" in
  *":$BIN:"*) ;;
  *)
    echo
    say "note: $BIN is not on your PATH."
    say "the desktop icon still works, but to run 'resswap' in a terminal, add:"
    say "    export PATH=\"\$PATH:$BIN\""
    say "to your ~/.bashrc"
    ;;
esac

echo
say "done. Check it with:  $BIN/resswap doctor"
echo
