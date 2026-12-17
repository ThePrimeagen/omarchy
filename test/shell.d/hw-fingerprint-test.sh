#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

detector="$ROOT/bin/omarchy-hw-fingerprint"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

make_device() {
  local root="$scratch/$1" id="$2" vendor="$3" product="$4" dev
  dev="$root/$id"
  mkdir -p "$dev"
  [[ -z $vendor ]] || printf '%s\n' "$vendor" >"$dev/idVendor"
  [[ -z $product ]] || printf '%s\n' "$product" >"$dev/product"
  printf '%s\n' "$dev"
}

add_interface() {
  mkdir -p "$1/$2"
  printf '%s\n' "$3" >"$1/$2/interface"
}

check() {
  local root="$scratch/$1" expected="$2" description="$3" status=0
  OMARCHY_USB_DEVICES_PATH="$root" "$detector" || status=$?
  if [[ $status == "$expected" ]]; then
    pass "$description"
  else
    fail "$description" "exit status $status, expected $expected"
  fi
}

# ControlVault 3+ names itself only on its interface descriptor.
dev=$(make_device broadcom 3-8 0a5c 58200)
add_interface "$dev" 3-8:1.0 'Broadcom ControlVault 3+ w/FingerPrint'
check broadcom 0 "a reader named only in its interface descriptor is detected"

# The interface scan accepts the same Elan and FPC names as the product scan.
dev=$(make_device elan-interface 1-1 0000 0000)
add_interface "$dev" 1-1:1.0 'ELAN:ARM-M4'
check elan-interface 0 "an interface descriptor naming Elan is detected"
dev=$(make_device fpc-interface 1-2 0000 0000)
add_interface "$dev" 1-2:1.0 'FPC Sensor Controller'
check fpc-interface 0 "an interface descriptor naming FPC is detected"

# Product names keep matching without an interface descriptor.
make_device elan 1-3 '' 'ELAN:ARM-M4' >/dev/null
check elan 0 "an Elan product name is detected"
make_device fpc 1-4 '' 'FPC L:0000 FW:1425046' >/dev/null
check fpc 0 "an FPC product name is detected"

# A listed vendor is trusted unless a kernel driver is bound.
make_device vendor 1-5 27c6 'Unnamed reader' >/dev/null
check vendor 0 "a listed vendor without a kernel driver is detected"
dev=$(make_device bound 1-6 27c6 'Unnamed reader')
mkdir -p "$dev/1-6:1.0/driver/usbhid"
check bound 1 "a listed vendor bound to a kernel driver is rejected"

# A ControlVault that doesn't name a fingerprint reader stays undetected.
dev=$(make_device smartcard 3-9 0a5c 5864)
add_interface "$dev" 3-9:1.0 'Broadcom ControlVault 3+'
check smartcard 1 "a ControlVault without a fingerprint name is not detected"
