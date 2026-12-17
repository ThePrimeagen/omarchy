echo "Set Sunshine capture to wlr if no capture method is configured"

if omarchy-cmd-missing sunshine; then
  exit 0
fi

sunshine_config="${XDG_CONFIG_HOME:-$HOME/.config}/sunshine/sunshine.conf"
if [[ -f $sunshine_config ]] && grep -Eq '^[[:space:]]*capture[[:space:]]*=' "$sunshine_config"; then
  exit 0
fi

mkdir -p "$(dirname "$sunshine_config")"
touch "$sunshine_config"
printf '\ncapture = wlr\n' >>"$sunshine_config"
