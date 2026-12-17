echo "Raise tmux's input-buffer-size for full-screen sixel images on foot"

tmux_config="$HOME/.config/tmux/tmux.conf"

if [[ -f $tmux_config ]] && ! grep -Eq '^[[:space:]]*set(-option)?[[:space:]].*[[:space:]]input-buffer-size([[:space:]]|$)' "$tmux_config"; then
  printf '\n# Raise the input buffer so full-screen sixel images on foot are not dropped.\nset -s input-buffer-size 16777216\n' >>"$tmux_config"
  omarchy-restart-tmux
fi
