#!/bin/bash

set -euo pipefail

source "$(dirname "$0")/base-test.sh"

unset GUM_STATUS
unset OMARCHY_UPDATE_FORCE
unset TEST_AVAILABLE_BYTES
unset TEST_DF_INVALID
unset TEST_FSTYPE TEST_TOTAL_BYTES TEST_BTRFS_UUID

source "$SHELL_TEST_DIR/fixtures/sudo-boundary-test.sh"
test_tmp="$boundary_tmp"
stub_bin="$SUDO_TEST_ROOT/bin"
test_home="$SUDO_TEST_HOME"
runtime_dir="$test_tmp/runtime"
snapshot_marker="$test_tmp/snapshot"
gum_marker="$test_tmp/gum"
mkdir -p "$runtime_dir"
for command in omarchy-update omarchy-update-requires-free-space omarchy-update-confirm; do
  rm -f "$stub_bin/$command"
  copy_boundary_file "bin/$command"
done

run_update() {
  SUDO_TEST_HOME="$test_home" \
  XDG_RUNTIME_DIR="$runtime_dir" \
  PATH="$stub_bin:$ROOT/bin:$PATH" \
  LC_ALL=C \
  OMARCHY_UPDATE_LOGGED=1 \
  TEST_AVAILABLE_BYTES=${TEST_AVAILABLE_BYTES:-$((9 * 1024 * 1024 * 1024))} \
  TEST_DF_INVALID=${TEST_DF_INVALID:-0} \
  TEST_FSTYPE=${TEST_FSTYPE:-ext4} \
  TEST_TOTAL_BYTES=${TEST_TOTAL_BYTES:-$((100 * 1024 * 1024 * 1024))} \
  TEST_BTRFS_UUID=${TEST_BTRFS_UUID:-fixture} \
  SNAPSHOT_MARKER="$snapshot_marker" \
  GUM_MARKER="$gum_marker" \
  GUM_STATUS=${GUM_STATUS:-1} \
    "$SUDO_TEST_ROOT/bin/omarchy-update" "$@"
}

write_stub() {
  local name="$1"
  local body="$2"

  rm -f "$stub_bin/$name"
  cat >"$stub_bin/$name" <<SH
#!/bin/bash
$body
SH
  chmod +x "$stub_bin/$name"
}

write_stub df '
if (( TEST_DF_INVALID )); then
  printf "Avail\nunknown\n"
elif [[ $* == *--output=size* ]]; then
  printf "Size\n%s\n" "${TEST_TOTAL_BYTES:-$TEST_AVAILABLE_BYTES}"
else
  printf "Avail\n%s\n" "$TEST_AVAILABLE_BYTES"
fi'

write_stub findmnt '
if [[ $* == *UUID* ]]; then
  printf "%s\n" "${TEST_BTRFS_UUID:-fixture}"
elif [[ $* == *FSTYPE* ]]; then
  printf "%s\n" "${TEST_FSTYPE:-ext4}"
fi'

write_stub gum '
printf "%s\n" "$*" >>"$GUM_MARKER"
if [[ ${1:-} == "confirm" ]]; then
  exit "$GUM_STATUS"
fi
exit 0'

write_stub omarchy-snapshot '
touch "$SNAPSHOT_MARKER"
exit 0'

for command in \
  omarchy-cmd-present \
  omarchy-toggle-idle \
  pkexec \
  systemd-inhibit \
  omarchy-update-dev \
  omarchy-update-pkg-prune \
  omarchy-update-legacy-mac-check \
  omarchy-update-keyring \
  omarchy-update-system-pkgs \
  omarchy-update-apple-graphics \
  omarchy-migrate \
  omarchy-update-aur-pkgs \
  omarchy-restart-browser \
  omarchy-update-mise \
  omarchy-update-orphan-pkgs \
  omarchy-update-boot \
  omarchy-hook \
  omarchy-update-analyze-logs \
  omarchy-restart-shell \
  omarchy-shell \
  omarchy-update-restart; do
  write_stub "$command" 'exit 0'
done
write_stub omarchy-update-available 'exit 1'
write_stub omarchy-done 'exit 0'
write_stub pkexec 'exec "$@"'

set +e
TEST_AVAILABLE_BYTES=$((9 * 1024 * 1024 * 1024)) \
  PATH="$stub_bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-update-requires-free-space" >/dev/null
status=$?
set -e
(( status == 1 )) || fail "free-space helper exits non-zero when disk space is low"
pass "free-space helper reports low disk space through its exit status"

set +e
output=$(run_update -y)
status=$?
set -e
(( status == 1 )) || fail "non-interactive update exits non-zero with low disk space"
[[ $output == *"You need at least 10 GiB free to safely update Omarchy."* ]] || fail "low disk space emits a warning"
[[ ! -f $gum_marker ]] || fail "non-interactive update does not prompt for low disk space"
[[ ! -f $snapshot_marker ]] || fail "non-interactive update stops before snapshotting with low disk space"
pass "non-interactive update stops with low disk space"

rm -f "$snapshot_marker" "$gum_marker"
set +e
output=$(run_update)
status=$?
set -e
(( status == 1 )) || fail "interactive update exits non-zero with low disk space"
[[ $output == *"You need at least 10 GiB free to safely update Omarchy."* ]] || fail "interactive low-space update explains the requirement"
[[ ! -f $gum_marker ]] || fail "interactive update stops before confirmation with low disk space"
[[ ! -f $snapshot_marker ]] || fail "interactive update stops before snapshotting with low disk space"
pass "interactive update stops before confirmation with low disk space"

rm -f "$snapshot_marker" "$gum_marker"
output=$(OMARCHY_UPDATE_FORCE=1 run_update -y)
[[ -z $output ]] || fail "forced update does not emit the free-space warning"
[[ ! -f $gum_marker ]] || fail "forced non-interactive update does not prompt"
[[ -f $snapshot_marker ]] || fail "forced update continues with low disk space"
pass "forced update skips the free-space requirement"

rm -f "$snapshot_marker" "$gum_marker"
output=$(TEST_AVAILABLE_BYTES=$((10 * 1024 * 1024 * 1024)) run_update -y)
[[ $output != *"You need at least 10 GiB free"* ]] || fail "space equal to the threshold does not produce a warning"
[[ -f $snapshot_marker ]] || fail "space equal to the threshold allows the update"
pass "disk-space threshold includes the exact boundary"

rm -f "$snapshot_marker" "$gum_marker"
GUM_STATUS=0 TEST_AVAILABLE_BYTES=$((10 * 1024 * 1024 * 1024)) run_update >/dev/null
grep -q "confirm --affirmative Yes --negative No Continue with update?" "$gum_marker" ||
  fail "interactive update with enough space uses the normal confirmation prompt"
[[ -f $snapshot_marker ]] || fail "accepting the normal confirmation starts the update"
pass "interactive update keeps the normal confirmation prompt when space is sufficient"

rm -f "$snapshot_marker"
output=$(TEST_DF_INVALID=1 run_update -y)
[[ -z $output ]] || fail "failed disk-space detection remains silent"
[[ -f $snapshot_marker ]] || fail "failed disk-space detection does not block the update"
pass "failed disk-space detection silently continues"

# Btrfs reports free space inside data chunks in df. A filesystem with almost no
# unallocated device space and little metadata headroom cannot be updated safely.
giB=$((1024 * 1024 * 1024))
btrfs_guard="$test_tmp/omarchy-update-requires-free-space"
sed "s|/sys/fs/btrfs|$test_tmp/sys/fs/btrfs|g" "$ROOT/bin/omarchy-update-requires-free-space" >"$btrfs_guard"
chmod +x "$btrfs_guard"
sysfs="$test_tmp/sys/fs/btrfs/fixture/allocation"
mkdir -p "$sysfs/data" "$sysfs/metadata" "$sysfs/system"
printf '%s\n' $((90 * giB)) >"$sysfs/data/disk_total"
printf '%s\n' $((9 * giB)) >"$sysfs/metadata/disk_total"
printf '%s\n' $((64 * 1024 * 1024)) >"$sysfs/system/disk_total"
printf '%s\n' $((5 * giB)) >"$sysfs/metadata/total_bytes"
printf '%s\n' $((4 * giB + 512 * 1024 * 1024)) >"$sysfs/metadata/bytes_used"
set +e
output=$(TEST_AVAILABLE_BYTES=$((20 * giB)) TEST_TOTAL_BYTES=$((100 * giB)) TEST_FSTYPE=btrfs \
  TEST_BTRFS_UUID=fixture PATH="$stub_bin:$ROOT/bin:$PATH" "$btrfs_guard")
status=$?
set -e
(( status == 1 )) || fail "btrfs guard stops when device is allocated and metadata headroom is low"
[[ $output == *"btrfs balance start -dusage=50 /"* ]] || fail "btrfs guard prints the rebalance remedy"
pass "btrfs guard detects exhausted device allocation despite df free space"
printf '%s\n' $((2 * giB)) >"$sysfs/metadata/bytes_used"
TEST_AVAILABLE_BYTES=$((20 * giB)) TEST_TOTAL_BYTES=$((100 * giB)) TEST_FSTYPE=btrfs \
  TEST_BTRFS_UUID=fixture PATH="$stub_bin:$ROOT/bin:$PATH" "$btrfs_guard" >/dev/null
pass "btrfs guard allows update when metadata has headroom"
