echo "Stop forcing Ghostty's epoll async backend"

ghostty_config="$HOME/.config/ghostty/config"

[[ -f $ghostty_config ]] || exit 0

if grep -Eq '^async-backend[[:space:]]*=[[:space:]]*epoll[[:space:]]*$' "$ghostty_config"; then
  sed --follow-symlinks -i \
    -e '/^# Fix general slowness on hyprland (https:\/\/github.com\/ghostty-org\/ghostty\/discussions\/3224)$/d' \
    -e '/^async-backend[[:space:]]*=[[:space:]]*epoll[[:space:]]*$/d' \
    "$ghostty_config"
fi
