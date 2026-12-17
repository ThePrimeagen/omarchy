echo "Refresh intel-lpmd wake-boost sleep hook to read the power profile over D-Bus"
dst=/usr/lib/systemd/system-sleep/omarchy-intel-lpmd-wake-boost
[[ -e $dst ]] || exit 0
cmp -s "$dst" <(sed 's#.*busctl --json=short get-property.*#  case $(timeout 2 powerprofilesctl get 2>/dev/null || true) in#' "$OMARCHY_PATH/default/systemd/system-sleep/omarchy-intel-lpmd-wake-boost") || exit 0
sudo install -Dm755 -o root -g root "$OMARCHY_PATH/default/systemd/system-sleep/omarchy-intel-lpmd-wake-boost" "$dst"
