echo "Match the Battle.net launcher to its umu/Proton window class"

# Battle.net runs under umu/Proton, whose windows report the class
# steam_app_battlenet. Existing copies of the desktop entry still declare the
# old class, so docks cannot tie the window to its launcher.
installed="$HOME/.local/share/applications/battlenet.desktop"
if [[ -f $installed ]] && grep -Fqx 'StartupWMClass=battle.net.exe' "$installed"; then
  sed -i --follow-symlinks 's/^StartupWMClass=battle\.net\.exe$/StartupWMClass=steam_app_battlenet/' "$installed"
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
fi
