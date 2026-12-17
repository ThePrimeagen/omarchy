echo "Enable background data block-group reclaim on Btrfs filesystems"

dropin=/etc/tmpfiles.d/omarchy-btrfs-reclaim.conf
[[ $(findmnt -no FSTYPE / 2>/dev/null) == "btrfs" ]] || exit 0

# A dev checkout can run ahead of omarchy-settings: stay pending until the
# drop-in lands so the setting persists across reboots too.
if [[ ! -r $dropin ]] || ! grep -Fq 'bg_reclaim_threshold' "$dropin"; then
  echo "Waiting for omarchy-settings to ship $dropin"
  exit 75
fi

for threshold in /sys/fs/btrfs/*/allocation/data/bg_reclaim_threshold; do
  [[ -r $threshold ]] || continue
  if [[ $(<"$threshold") != "50" ]]; then
    sudo /usr/bin/systemd-tmpfiles --create --boot "$dropin"
    break
  fi
done
