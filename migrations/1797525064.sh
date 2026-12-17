echo "Refresh the Foot theme so light themes report light mode"

foot_ini="$HOME/.local/state/omarchy/current/theme/foot.ini"
[[ -f $foot_ini ]] || exit 0
grep -q '^initial-color-theme=' "$foot_ini" && exit 0

omarchy-theme-refresh
