echo "Add Ctrl+Shift copy and paste bindings to Foot"

# Universal clipboard bindings now send Ctrl+Shift+C/V to terminals, but older
# Foot configs replace Foot's defaults with Insert-only bindings. Add the new
# chords to those legacy lines without touching customized configs.
foot_config="${XDG_CONFIG_HOME:-$HOME/.config}/foot/foot.ini"

if [[ -f $foot_config ]]; then
  if grep -qxF 'clipboard-copy=Control+Insert' "$foot_config"; then
    sed -i --follow-symlinks 's/^clipboard-copy=Control+Insert$/clipboard-copy=Control+Insert Control+Shift+c XF86Copy/' "$foot_config"
  fi
  if grep -qxF 'clipboard-paste=Shift+Insert' "$foot_config"; then
    sed -i --follow-symlinks 's/^clipboard-paste=Shift+Insert$/clipboard-paste=Shift+Insert Control+Shift+v XF86Paste/' "$foot_config"
  fi
fi
