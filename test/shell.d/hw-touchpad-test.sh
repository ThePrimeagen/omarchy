#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

require_command jq

touchpad="$ROOT/bin/omarchy-hw-touchpad"
test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

stub_bin="$test_tmp/bin"
mkdir -p "$stub_bin"
cat >"$stub_bin/hyprctl" <<'SH'
#!/bin/bash
printf '%s\n' "$HYPRLAND_MICE"
SH
chmod +x "$stub_bin/hyprctl"

write_event() {
  local dir=$1 event=$2 name=$3 dev=$4 integration=${5:-}
  mkdir -p "$dir/input/$event/device" "$dir/udev"
  printf '%s\n' "$name" >"$dir/input/$event/device/name"
  printf '%s\n' "$dev" >"$dir/input/$event/dev"
  printf 'E:ID_INPUT_TOUCHPAD=1\n' >"$dir/udev/c$dev"
  if [[ -n $integration ]]; then
    printf 'E:ID_INPUT_TOUCHPAD_INTEGRATION=%s\n' "$integration" >>"$dir/udev/c$dev"
  fi
}

detect() {
  local dir=$1 mice=$2
  HYPRLAND_MICE="$mice" PATH="$stub_bin:$PATH" \
    OMARCHY_INPUT_CLASS_PATH="$dir/input" \
    OMARCHY_UDEV_DATA_PATH="$dir/udev" \
    bash "$touchpad"
}

both='{"mice":[{"name":"apple-wireless-trackpad"},{"name":"synps/2-synaptics-touchpad"}]}'

d="$test_tmp/order"
write_event "$d" event17 'SynPS/2 Synaptics TouchPad' 13:81 internal
write_event "$d" event19 'Apple Wireless Trackpad' 13:83 external
[[ $(detect "$d" "$both") == "synps/2-synaptics-touchpad" ]] ||
  fail "an internal touchpad wins over an earlier named external trackpad" "$(detect "$d" "$both")"
pass "an internal touchpad wins over an earlier named external trackpad"

d="$test_tmp/nameless"
write_event "$d" event17 'Apple MTP Multi-Touch' 13:81 internal
write_event "$d" event19 'Apple Wireless Trackpad' 13:83 external
mice='{"mice":[{"name":"apple-wireless-trackpad"},{"name":"apple-mtp-multi-touch"}]}'
[[ $(detect "$d" "$mice") == "apple-mtp-multi-touch" ]] ||
  fail "a name-less internal touchpad wins over a named external trackpad" "$(detect "$d" "$mice")"
pass "a name-less internal touchpad wins over a named external trackpad"

d="$test_tmp/unclassified"
write_event "$d" event17 'SynPS/2 Synaptics TouchPad' 13:81
write_event "$d" event19 'Apple Wireless Trackpad' 13:83
[[ $(detect "$d" "$both") == "apple-wireless-trackpad" ]] ||
  fail "without integration data the first name match is kept" "$(detect "$d" "$both")"
pass "without integration data the first name match is kept"
