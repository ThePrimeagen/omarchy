echo "Enable systemd-coredump core dumps so crash-watch receives them"

core_pattern=/proc/sys/kernel/core_pattern
service=/etc/systemd/system/omarchy-coredump.service
handler=/usr/lib/systemd/systemd-coredump

[[ -r $core_pattern ]] || exit 0
[[ -x $handler ]] || exit 0

# A dev checkout can run ahead of omarchy-settings: stay pending until the
# service and sysctl drop-in land so the setting persists across reboots too.
if [[ ! -r $service ]] ||
  ! grep -Fq 'kernel.core_pattern' /etc/sysctl.d/99-omarchy-desktop.conf; then
  echo "Waiting for omarchy-settings to ship $service and the core_pattern sysctl"
  exit 75
fi

# Enable it for future boots and start it now so the handler is in place
# without a reboot. Both are idempotent: enabling an enabled unit and
# re-running the oneshot only re-applies the same sysctl key.
sudo systemctl enable --now omarchy-coredump.service
