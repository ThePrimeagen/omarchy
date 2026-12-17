echo "Remove the session-wide QT_QPA_PLATFORM fallback list from the running session"

systemctl --user show-environment >/dev/null 2>&1 || exit 0

if systemctl --user show-environment | grep -Fqx 'QT_QPA_PLATFORM=wayland;xcb'; then
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    hyprctl eval 'hl.env("QT_QPA_PLATFORM", "", true)' >/dev/null 2>&1 || true
  fi
  systemctl --user unset-environment QT_QPA_PLATFORM
fi
