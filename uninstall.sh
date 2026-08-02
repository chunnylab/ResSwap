#!/usr/bin/env bash
# uninstall.sh — remove what install.sh added. Your config is kept unless you
# pass --purge. The checkout itself is never touched.

set -euo pipefail

BIN="${XDG_BIN_HOME:-$HOME/.local/bin}"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/resswap"
DESKTOP_DIR=$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")

PURGE=0
for arg in "$@"; do
  case "$arg" in
    --purge) PURGE=1 ;;
    -h|--help) echo "usage: $0 [--purge]   (--purge also deletes $CONFIG_DIR)"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

say() { printf '  %s\n' "$*"; }

echo
for cmd in resswap resswap-gui resswap-menu; do
  # only remove our own symlinks — never a real file someone else put there
  if [ -L "$BIN/$cmd" ]; then rm -f "$BIN/$cmd"; say "removed $BIN/$cmd"; fi
done

for f in "$APPS/resswap.desktop" "$DESKTOP_DIR/resswap.desktop"; do
  if [ -e "$f" ]; then rm -f "$f"; say "removed $f"; fi
done

command -v update-desktop-database >/dev/null 2>&1 \
  && update-desktop-database "$APPS" 2>/dev/null || true

if [ "$PURGE" -eq 1 ]; then
  rm -rf "$CONFIG_DIR"; say "removed $CONFIG_DIR"
else
  say "kept your config in $CONFIG_DIR (use --purge to delete it)"
fi
echo
