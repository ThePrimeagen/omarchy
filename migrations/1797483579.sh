echo "Drop Foot's working-directory flag so terminals open in folders whose paths contain a colon"

installed=$HOME/.local/share/applications/foot.desktop
[[ -f $installed ]] || exit 0

if grep -q '^X-TerminalArgDir=' "$installed"; then
  grep -v '^X-TerminalArgDir=' "$installed" >"$installed.omarchy-migrate" &&
    cat "$installed.omarchy-migrate" >"$installed"
  rm -f "$installed.omarchy-migrate"
fi
