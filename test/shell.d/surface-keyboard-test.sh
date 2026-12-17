#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

leaf="$ROOT/install/hardware/fix-surface-keyboard.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

stub_bin="$test_tmp/bin"
mkdir -p "$stub_bin"
printf '#!/bin/bash\nexit 0\n' >"$stub_bin/omarchy-hw-surface"
printf '#!/bin/bash\nexit 0\n' >"$stub_bin/omarchy-hw-x86"
printf '#!/bin/bash\necho "surface_aggregator 16384 0"\n' >"$stub_bin/lsmod"
chmod +x "$stub_bin"/*

run_leaf() {
  local output=$1
  PATH="$stub_bin:$PATH" OMARCHY_SURFACE_MKINITCPIO_DIR="$output" \
    bash -eE -c 'source "$1"' bash "$leaf"
}

amd_dir="$test_tmp/amd"
run_leaf "$amd_dir" >/dev/null || fail "the AMD Surface setup runs"
[[ $(cat "$amd_dir/surface_device_modules.conf" 2>/dev/null) == "MODULES+=(surface_aggregator surface_aggregator_registry surface_aggregator_hub surface_hid_core surface_hid surface_kbd hid_multitouch 8250_dw)" ]] ||
  fail "an AMD Surface gets the Surface HID modules without Intel modules" "$(cat "$amd_dir/surface_device_modules.conf" 2>/dev/null)"
pass "an AMD Surface with no pinctrl module gets the Surface keyboard modules"

printf '#!/bin/bash\necho "pinctrl_tigerlake 28672 0"\n' >"$stub_bin/lsmod"
chmod +x "$stub_bin/lsmod"
intel_dir="$test_tmp/intel"
run_leaf "$intel_dir" >/dev/null || fail "the Intel Surface setup runs"
[[ $(cat "$intel_dir/surface_device_modules.conf" 2>/dev/null) == "MODULES+=(pinctrl_tigerlake surface_aggregator surface_aggregator_registry surface_aggregator_hub surface_hid_core surface_hid surface_kbd intel_lpss_pci 8250_dw)" ]] ||
  fail "an Intel Surface appends its pinctrl and LPSS modules" "$(cat "$intel_dir/surface_device_modules.conf" 2>/dev/null)"
pass "an Intel Surface still appends its autodetected pinctrl module"
