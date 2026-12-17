echo "Keep USB controllers awake so Bluetooth devices reconnect after idle"

# usbcore is built into linux-omarchy, so the shipped modprobe.d drop-in could
# never set autosuspend=-1. The packaged command lines now pass the parameter;
# rebuild the boot images that were baked before it landed.

param=usbcore.autosuspend=-1
defaults_conf=/etc/limine-entry-tool.d/omarchy-defaults.conf
systemd_boot_defaults=$OMARCHY_PATH/default/boot/cmdline-defaults.conf
rebuild_marker=/var/lib/omarchy/migrations/1797527364-boot

[[ ! -e $rebuild_marker ]] || exit 0

if [[ -r /proc/cmdline ]] && grep -Eq '(^|[[:space:]])usbcore\.autosuspend=-1([[:space:]]|$)' /proc/cmdline; then
  exit 0
fi

backends=$(omarchy-boot-backend --managed 2>/dev/null || true)
[[ -n $backends && $backends != "none" ]] || exit 0

if grep -qx 'limine' <<<"$backends" && [[ -r $defaults_conf ]] &&
  ! grep -Fq "$param" "$defaults_conf"; then
  echo "Waiting for omarchy-settings to add $param to $defaults_conf"
  exit 75
fi

if grep -qx 'systemd-boot' <<<"$backends" && [[ -r $systemd_boot_defaults ]] &&
  ! grep -Fq "$param" "$systemd_boot_defaults"; then
  echo "Waiting for omarchy-settings to add $param to $systemd_boot_defaults"
  exit 75
fi

if ! sudo omarchy-boot-rebuild; then
  echo "A boot image was not rebuilt. Fix the error above, then run omarchy-migrate again before rebooting." >&2
  exit 1
fi

sudo install -Dm644 /dev/null "$rebuild_marker"
omarchy-state set reboot-required
