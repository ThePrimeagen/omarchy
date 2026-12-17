echo "Configure local speech voices for Brave"

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
flags_files=()
if omarchy-pkg-present brave-bin; then
  flags_files+=("$config_home/brave-flags.conf")
fi
if omarchy-pkg-present brave-origin-bin; then
  flags_files+=("$config_home/brave-origin-flags.conf")
fi
(( ${#flags_files[@]} )) || exit 0

omarchy-setup-brave-speech "${flags_files[@]}"
