echo "Stop Omarchy's T3 Code launcher duplicating the sign-in link handler"

applications="$HOME/.local/share/applications"
launcher="$applications/t3code.desktop"
appimage="$HOME/.local/share/t3code/T3-Code.AppImage"

# Only edit the launcher Omarchy installed; T3 Code handles t3code:// itself.
if [[ -f $launcher ]] && grep -Fqx "TryExec=$appimage" "$launcher"; then
  sed -i --follow-symlinks -e 's|x-scheme-handler/t3code;||g' -e 's|x-scheme-handler/t3code$||g' "$launcher"
  update-desktop-database "$applications" &>/dev/null || true
fi

# Point a saved default at the handler T3 Code writes on launch.
for list in "${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list" "$applications/mimeapps.list"; do
  [[ -f $list && -w $list ]] || continue
  sed -i --follow-symlinks 's|^\(x-scheme-handler/t3code\)=t3code\.desktop|\1=com.t3tools.T3Code.desktop|' "$list"
done
