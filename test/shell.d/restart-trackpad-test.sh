#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

stub="$tmpdir/bin"
drivers="$tmpdir/drivers"
mkdir -p "$stub" "$drivers/elan_i2c/7-0015/input" "$drivers/i2c_hid_acpi/i2c-ELAN1000:00/hid/input"

printf '#!/bin/bash\nexit 0\n' >"$stub/omarchy-toggle-input-device"
printf '#!/bin/bash\nexit 1\n' >"$stub/lsmod"
printf '#!/bin/bash\n:\n' >"$stub/sleep"
printf '#!/bin/bash\n[[ ${!#} == */input-touchpad ]] && echo ID_INPUT_TOUCHPAD=1\n' >"$stub/udevadm"
printf '#!/bin/bash\nexec "$@"\n' >"$stub/sudo"
chmod +x "$stub"/*
touch "$drivers/elan_i2c/7-0015/input/input-touchpad" "$drivers/i2c_hid_acpi/i2c-ELAN1000:00/hid/input/input-touchpad"

run_reset() {
  PATH="$stub:$PATH" OMARCHY_I2C_HID_DRIVER_PATH="$drivers" "$ROOT/bin/omarchy-restart-trackpad"
}

run_reset >/dev/null
[[ $(<"$drivers/elan_i2c/unbind") == "7-0015" ]] || fail "elan_i2c short-name touchpad is reset"
[[ $(<"$drivers/i2c_hid_acpi/bind") == "i2c-ELAN1000:00" ]] || fail "i2c_hid_acpi nested HID touchpad is reset"
pass "resets touchpads under both i2c_hid_acpi and elan_i2c"

rm -rf "$drivers"/*
set +e
output=$(run_reset 2>&1)
status=$?
set -e
(( status != 0 )) || fail "exits nonzero when no touchpad is found"
[[ $output == *"No trackpad found"* ]] || fail "reports when no trackpad is found" "$output"
pass "fails loudly when no touchpad is found"
