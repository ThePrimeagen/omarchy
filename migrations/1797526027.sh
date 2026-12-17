echo "Remove fred=on from the kernel command line"

# Linux 7.1 enables FRED by default and treats fred=on as an unknown option
# passed to init. Remove the drop-in and the line older installs appended to
# /etc/default/limine, then rebuild the boot image.

default_conf=/etc/default/limine
dropin_name=intel-panther-lake-fred
limine_dropin=/etc/limine-entry-tool.d/$dropin_name.conf
cmdline_dropin=/etc/cmdline.d/$dropin_name.conf
owed_marker=/var/lib/omarchy/migrations/1797526027-owed

# Written before the files go and removed only after the rebuild: once they are
# gone, they no longer show that a rebuild is owed, so a retry after a failed
# rebuild goes by this instead.
if [[ ! -e $owed_marker ]]; then
  if [[ ! -e $limine_dropin && ! -e $cmdline_dropin ]] &&
    ! { [[ -f $default_conf ]] && grep -Fxq 'KERNEL_CMDLINE[default]+=" fred=on"' "$default_conf"; }; then
    exit 0
  fi

  sudo install -Dm644 /dev/null "$owed_marker"
fi

sudo omarchy-boot-cmdline unset "$dropin_name"

if [[ -f $default_conf ]] && grep -Fxq 'KERNEL_CMDLINE[default]+=" fred=on"' "$default_conf"; then
  sudo sed -i -e '/^# Intel Panther Lake FRED support$/d' \
    -e '/^KERNEL_CMDLINE\[default\]+=" fred=on"$/d' "$default_conf"
fi

if ! sudo omarchy-boot-rebuild; then
  echo "A boot image was not rebuilt. Fix the error above, then run omarchy-migrate again before rebooting." >&2
  exit 1
fi

omarchy-state set reboot-required
sudo rm -f "$owed_marker"
