echo "Seed the hyprctl wrapper so Lua load failures print under `hyprctl configerrors`"

# `hyprctl configerrors` prints nothing for a Lua load failure Hyprland
# still shows in its error bar, so seed the wrapper that prints the
# failure Omarchy's Hyprland bootstrap records. A wrapper of the user's
# own that does not mention that record is left alone.
mkdir -p "$HOME/.local/state/omarchy" "$HOME/.local/bin"
wrapper="$HOME/.local/bin/hyprctl"
if [[ ! -e $wrapper ]] || grep -qF "hyprland-config-error" "$wrapper"; then
  cp "$OMARCHY_PATH/default/hypr/hyprctl" "$wrapper"
  chmod +x "$wrapper"
fi
