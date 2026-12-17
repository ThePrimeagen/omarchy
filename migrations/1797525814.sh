echo "Pin Electron password store to gnome-libsecret"

# Electron apps do not auto-detect GNOME Keyring on Hyprland and fall back to
# basic_text, which raises a keyring error. Pin the backend like the browser
# flags do, for both the shared and any versioned Electron flags files.
if [[ ! -e $HOME/.config/electron-flags.conf ]]; then
  mkdir -p "$HOME/.config"
  echo '--password-store=gnome-libsecret' >"$HOME/.config/electron-flags.conf"
fi

for flags_file in "$HOME"/.config/electron*-flags.conf; do
  [[ -f $flags_file ]] || continue
  grep -q -- '--password-store=' "$flags_file" && continue

  if [[ -n $(tail -c1 "$flags_file") ]]; then
    echo >>"$flags_file"
  fi
  echo '--password-store=gnome-libsecret' >>"$flags_file"
done
