echo "Let a lone Shift reactivate an input method after the terminal Ctrl+Space prefix"

# Only fill the stock ActivateKeys list, leaving custom activation keys alone.
config="${FCITX_CONFIG_HOME:-${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5}/config"
if [[ -f $config ]] && awk '
  /^\[Hotkey\/ActivateKeys\]$/ { in_list = 1; found = 1; next }
  /^\[/ { in_list = 0 }
  in_list && /=/ {
    entries++
    if ($0 == "0=Henkan") stock = 1
  }
  END { exit !(found && entries == 1 && stock) }
' "$config"; then
  sed -i --follow-symlinks '/^\[Hotkey\/ActivateKeys\]$/a 1=Shift_L' "$config"
  busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadConfig 2>/dev/null || true
fi
