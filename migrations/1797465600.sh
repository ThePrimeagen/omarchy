echo "Append the Surface early modules instead of resetting MODULES and rebuild the initramfs"

# install/hardware/fix-surface-keyboard.sh wrote MODULES=(...) into this drop-in,
# which sorted after nvidia.conf and discarded the NVIDIA modules (and any from
# /etc/mkinitcpio.conf) from the initramfs. Repair only the file exactly as the
# installer wrote it, keeping an administrator's edited or custom file untouched,
# and rebuild once so the next image carries the NVIDIA early KMS modules.
conf_dir="${OMARCHY_MKINITCPIO_CONF_DIR:-/etc/mkinitcpio.conf.d}"
conf="$conf_dir/surface_device_modules.conf"
owed_marker="${OMARCHY_SURFACE_REBUILD_OWED:-/var/lib/omarchy/migrations/1797465600-owed}"
pinctrl='pinctrl_[a-z0-9_]+'
legacy='^MODULES=\('"($pinctrl[[:space:]]+)+"'surface_aggregator surface_aggregator_registry surface_aggregator_hub surface_hid_core surface_hid surface_kbd intel_lpss_pci 8250_dw\)$'

needs_edit=0
if [[ -f $conf && -r $conf ]]; then
  content=$(<"$conf")
  [[ $content =~ $legacy ]] && needs_edit=1
fi
(( needs_edit )) || [[ -e $owed_marker ]] || exit 0

if (( needs_edit )); then
  # Record the owed rebuild before editing so a failed rebuild retries on the
  # next run instead of finding the file already repaired and skipping.
  sudo install -Dm644 /dev/null "$owed_marker"
  echo "Appending the Surface modules to MODULES and rebuilding the boot image"
  sudo sed -i '1s/^MODULES=(/MODULES+=(/' "$conf"
else
  echo "Rebuilding the boot image to pick up the Surface module fix"
fi

if ! sudo omarchy-boot-rebuild; then
  echo "A boot image was not rebuilt. Fix the error above, then run omarchy-migrate again before rebooting." >&2
  exit 1
fi

omarchy-state set reboot-required
sudo rm -f "$owed_marker"
