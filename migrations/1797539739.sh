echo "Write the Surface keyboard modules into existing x86 Surface boot images"

# See install/hardware/fix-surface-keyboard.sh. Installs made before the AMD
# fallback never wrote surface_device_modules.conf on an AMD Surface. The
# drop-in is in the boot image, so it takes a rebuild. The marker records the
# machine-wide rebuild, and a failed rebuild leaves it absent for a retry.
rebuild_marker=/var/lib/omarchy/migrations/1797539739

if ! omarchy-hw-surface || ! omarchy-hw-x86 || [[ -e $rebuild_marker ]]; then
  exit 0
fi

sudo env PATH="$PATH" OMARCHY_PATH="$OMARCHY_PATH" bash -euo pipefail -c '
  source "$OMARCHY_PATH/install/hardware/fix-surface-keyboard.sh"
'

if ! sudo omarchy-boot-rebuild; then
  echo "A boot image was not rebuilt. Fix the error above, then run omarchy-migrate again before rebooting." >&2
  exit 1
fi

sudo install -Dm644 /dev/null "$rebuild_marker"
omarchy-state set reboot-required
