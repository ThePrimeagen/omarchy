echo "Remove duplicate Sunshine Hyprland autostart"

autostart="$HOME/.config/hypr/autostart.lua"
[[ -f $autostart ]] || exit 0
sed --follow-symlinks -i '\|^o\.launch_on_start("sunshine")$|d' "$autostart"
