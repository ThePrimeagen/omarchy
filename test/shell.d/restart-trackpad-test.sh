#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mkdir -p "$test_tmp/bin" "$test_tmp/empty-i2c" "$test_tmp/i2c/i2c-0/input/input0"
cat >"$test_tmp/bin/omarchy-toggle-input-device" <<'SH'
#!/bin/bash
exit 0
SH
cat >"$test_tmp/bin/lsmod" <<'SH'
#!/bin/bash
[[ ${FAKE_LSMOD:-} == intel_quicki2c ]] && echo intel_quicki2c
exit 0
SH
cat >"$test_tmp/bin/udevadm" <<'SH'
#!/bin/bash
echo ID_INPUT_TOUCHPAD=1
SH
cat >"$test_tmp/bin/sleep" <<'SH'
#!/bin/bash
exit 0
SH
cat >"$test_tmp/bin/sudo" <<'SH'
#!/bin/bash
[[ -n ${FAKE_SUDO_FAIL:-} && $* == *"$FAKE_SUDO_FAIL"* ]] && exit 1
exit 0
SH
chmod +x "$test_tmp/bin/"*

run_trackpad() {
  local driver="$1"
  shift
  status=0
  output=$(env "$@" OMARCHY_I2C_HID_DRIVER_PATH="$driver" PATH="$test_tmp/bin:$PATH" \
    "$ROOT/bin/omarchy-restart-trackpad" 2>&1) || status=$?
}

run_trackpad "$test_tmp/empty-i2c"
(( status == 1 )) || fail "unsupported trackpad driver reports failure (status $status)" "$output"
[[ $output == *"No supported trackpad driver found to reset."* ]] || fail "unsupported trackpad driver explains the failure" "$output"
pass "restart-trackpad fails clearly when no supported driver is present"

run_trackpad "$test_tmp/i2c"
(( status == 0 )) || fail "i2c trackpad reset succeeds (status $status)" "$output"
[[ $output == *"Done"* ]] || fail "i2c trackpad reset reports completion" "$output"
pass "restart-trackpad resets a supported i2c trackpad"

run_trackpad "$test_tmp/i2c" FAKE_SUDO_FAIL=bind
(( status == 1 )) || fail "failed i2c rebind reports failure (status $status)" "$output"
[[ $output == *"Failed to reset i2c-0."* ]] || fail "failed i2c rebind explains the failure" "$output"
pass "restart-trackpad fails when the i2c rebind fails"

run_trackpad "$test_tmp/empty-i2c" FAKE_LSMOD=intel_quicki2c
(( status == 0 )) || fail "intel_quicki2c reload succeeds (status $status)" "$output"
pass "restart-trackpad reloads intel_quicki2c"

run_trackpad "$test_tmp/empty-i2c" FAKE_LSMOD=intel_quicki2c FAKE_SUDO_FAIL=modprobe
(( status == 1 )) || fail "failed intel_quicki2c reload reports failure (status $status)" "$output"
[[ $output == *"Failed to reload intel_quicki2c."* ]] || fail "failed intel_quicki2c reload explains the failure" "$output"
pass "restart-trackpad fails when the intel_quicki2c reload fails"
