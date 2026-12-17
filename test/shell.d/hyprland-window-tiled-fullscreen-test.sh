#!/bin/bash

source "$(dirname "$0")/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
mkdir -p "$mock_bin"

cat >"$mock_bin/hyprctl" <<'SH'
#!/bin/bash

if [[ $1 == "activewindow" ]]; then
  printf '{"fullscreen":%s,"fullscreenClient":%s}\n' "$TEST_FULLSCREEN" "$TEST_FULLSCREEN_CLIENT"
else
  printf '%s\n' "$*"
fi
SH
chmod +x "$mock_bin/hyprctl"

run_toggle() {
  TEST_FULLSCREEN="$1" TEST_FULLSCREEN_CLIENT="$2" PATH="$mock_bin:$PATH" \
    "$ROOT/bin/omarchy-hyprland-window-tiled-fullscreen-toggle"
}

[[ $(run_toggle 2 2) == *"internal = 0, client = 2"* ]] || fail "true fullscreen drops into tiled fullscreen"
[[ $(run_toggle 0 2) == *"internal = 0, client = 0"* ]] || fail "tiled fullscreen exits to normal"
[[ $(run_toggle 1 2) == *"internal = 0, client = 2"* ]] || fail "maximized with client fullscreen drops into tiled fullscreen"
pass "tiled fullscreen toggle checks both fullscreen fields"
