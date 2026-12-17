echo "Show the mouse pointer in screen shares by default"

xdph_conf="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/xdph.conf"
[[ -f $xdph_conf ]] || exit 0
grep -Eq '^[[:space:]]*cursor_mode[[:space:]]*=' "$xdph_conf" && exit 0
grep -Eq '^[[:space:]]*screencopy[[:space:]]*\{' "$xdph_conf" || exit 0

sed -i --follow-symlinks '/^[[:space:]]*screencopy[[:space:]]*{/a\    cursor_mode = 2' "$xdph_conf"

if systemctl --user is-active --quiet xdg-desktop-portal-hyprland.service 2>/dev/null; then
  if ! systemctl --user restart xdg-desktop-portal-hyprland.service; then
    echo "Failed to restart xdg-desktop-portal-hyprland" >&2
  fi
fi
