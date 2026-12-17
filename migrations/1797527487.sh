echo "Use output-relative coordinates for region screen sharing"

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
config="$config_home/hyprland-preview-share-picker/config.yaml"

[[ -f $config ]] || exit 0

# Dotfile managers may own the file or a parent directory through a symlink.
# Preserve that layout rather than detaching or editing its target.
path="$config"
while [[ $path != "$config_home" && $path != / ]]; do
  if [[ -L $path ]]; then
    echo "Preserving symlink-managed share-picker config: $config"
    exit 0
  fi
  path=$(dirname "$path")
done
if [[ -L $config_home ]]; then
  echo "Preserving symlink-managed share-picker config: $config"
  exit 0
fi

# Only the shipped command is rewritten; a customised command is left alone.
if grep -qxF "  command: slurp -f '%o@%x,%y,%w,%h'" "$config"; then
  sed -i "s/^  command: slurp -f '%o@%x,%y,%w,%h'\$/  command: slurp -f '%o@%X,%Y,%W,%H'/" "$config"
fi
