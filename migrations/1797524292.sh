echo "Fix tmux OSC 52 clipboard copies through mosh"

tmux_config="$HOME/.config/tmux/tmux.conf"

if [[ -f $tmux_config ]] && ! grep -Eq 'terminal-overrides.*Ms[@=]' "$tmux_config"; then
  cat >>"$tmux_config" <<'EOF'

# Name the clipboard target so OSC 52 copies survive mosh.
set -ag terminal-overrides ",*:Ms=\\E]52;%?%p1%l%{0}%=%tc%e%p1%s%;;%p2%s\\007"
EOF

  if tmux has-session 2>/dev/null && ! tmux show-options -g terminal-overrides 2>/dev/null | grep -Eq 'Ms[@=]'; then
    tmux set-option -ag terminal-overrides ',*:Ms=\E]52;%?%p1%l%{0}%=%tc%e%p1%s%;;%p2%s\007'
  fi
fi
