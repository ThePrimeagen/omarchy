#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

template="$ROOT/default/snapper/root"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

fake_bin="$test_tmp/bin"
mkdir -p "$fake_bin"

cat >"$fake_bin/snapper" <<'STUB'
#!/bin/bash
printf 'snapper %s\n' "$*" >>"$TEST_LOG"
STUB
chmod +x "$fake_bin/snapper"

cat >"$fake_bin/systemctl" <<'STUB'
#!/bin/bash
printf 'systemctl %s\n' "$*" >>"$TEST_LOG"
STUB
chmod +x "$fake_bin/systemctl"

cat >"$fake_bin/omarchy-boot-backend" <<'STUB'
#!/bin/bash
echo "${BOOT_BACKEND:-limine}"
STUB
chmod +x "$fake_bin/omarchy-boot-backend"

printf '#!/bin/bash\necho "${ROOT_FSTYPE:-btrfs}"\n' >"$fake_bin/stat"
chmod +x "$fake_bin/stat"

configure() {
  TEST_LOG="$test_tmp/calls.log" \
  PATH="${CONFIGURE_PATH:-$fake_bin:$ROOT/bin:$PATH}" \
  OMARCHY_SNAPPER_CONFIGURE_TEST=1 \
  OMARCHY_PATH="$ROOT" \
  OMARCHY_SNAPPER_CONFIG_PATH="$test_tmp/etc/snapper/configs/root" \
  OMARCHY_SNAPPER_CONF_PATH="$test_tmp/etc/conf.d/snapper" \
    bash -euo pipefail "$ROOT/install/config/snapper.sh" >"$test_tmp/out"
}

# A non-btrfs root has no Snapper subvolume to configure.
: >"$test_tmp/calls.log"
ROOT_FSTYPE=ext4 configure
grep -Fxq 'Skipping Omarchy Snapper: / is not btrfs' "$test_tmp/out" ||
  fail "snapshot configure reports a skipped non-btrfs root"
[[ ! -e $test_tmp/etc/snapper/configs/root && ! -s $test_tmp/calls.log ]] ||
  fail "snapshot configure leaves a non-btrfs root alone"
pass "snapshot configure skips a non-btrfs root"

# Systems without snapper, such as aarch64, must let apply system continue.
no_snapper_bin="$test_tmp/no-snapper-bin"
mkdir -p "$no_snapper_bin"
ln -s "$ROOT/bin/omarchy-cmd-present" "$(command -v bash)" "$no_snapper_bin/"
: >"$test_tmp/calls.log"
CONFIGURE_PATH="$no_snapper_bin" configure
grep -Fxq 'Skipping Omarchy Snapper: snapper is not installed' "$test_tmp/out" ||
  fail "snapshot configure reports missing snapper"
[[ ! -e $test_tmp/etc/snapper/configs/root && ! -s $test_tmp/calls.log ]] ||
  fail "snapshot configure leaves systems without snapper alone"
pass "snapshot configure skips systems without snapper"

configure

cmp -s "$template" "$test_tmp/etc/snapper/configs/root" || fail "snapshot configure installs the Omarchy Snapper template"
grep -Fx 'SNAPPER_CONFIGS="root"' "$test_tmp/etc/conf.d/snapper" >/dev/null || fail "snapshot configure writes /etc/conf.d/snapper"
grep -Fx 'systemctl disable --now snapper-timeline.timer' "$test_tmp/calls.log" >/dev/null || fail "snapshot configure disables timeline snapshots"
grep -Fx 'systemctl enable --now snapper-cleanup.timer limine-snapper-sync.service' "$test_tmp/calls.log" >/dev/null || fail "snapshot configure enables cleanup and Limine snapshot sync"
pass "snapshot configure normalizes Snapper policy and services"

for backend in systemd-boot none; do
  : >"$test_tmp/calls.log"
  BOOT_BACKEND=$backend configure
  grep -Fxq 'systemctl enable --now snapper-cleanup.timer' "$test_tmp/calls.log" ||
    fail "with backend $backend, snapshot configure enables cleanup without Limine snapshot sync" "$(cat "$test_tmp/calls.log")"
  pass "with backend $backend, Limine snapshot sync stays off"
done
