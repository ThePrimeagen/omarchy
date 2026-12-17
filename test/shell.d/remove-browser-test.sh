#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
browser_pid=""
trap '[[ -z $browser_pid ]] || kill "$browser_pid" 2>/dev/null || true; rm -rf "$test_tmp"' EXIT
mock_bin="$test_tmp/bin"
mkdir -p "$mock_bin"
cp "$(command -v sleep)" "$test_tmp/browser"
stub() { printf '#!/bin/bash\n%s\n' "$2" >"$mock_bin/$1"; chmod +x "$mock_bin/$1"; }
stub pacman 'if [[ $1 == "-Qq" ]]; then printf "%s\n" google-chrome brave-origin-beta-bin; elif [[ $1 == "-Qlq" ]]; then printf "%s\n" "$TEST_BROWSER_BIN"; fi'
stub sudo 'printf "%s\n" "$*" >>"$TEST_LOG"'
stub systemctl 'case $2 in is-active) [[ ${TEST_PREWARM:-0} == 1 ]] ;; show) echo "${TEST_MAINPID:-0}" ;; stop) printf "%s\n" "$*" >>"$TEST_LOG"; kill "${TEST_MAINPID:-0}" 2>/dev/null || true ;; *) printf "%s\n" "$*" >>"$TEST_LOG" ;; esac'
stub hyprctl 'echo "${TEST_CLIENTS:-[]}"'
stub omarchy-cmd-default-browser 'echo "${TEST_DEFAULT_BROWSER:-}"'
chmod +x "$test_tmp/browser"
export HOME="$test_tmp" PATH="$mock_bin:$ROOT/bin:$PATH" TEST_BROWSER_BIN="$test_tmp/browser" TEST_LOG="$test_tmp/log"
"$test_tmp/browser" 30 &
browser_pid=$!
rm "$test_tmp/browser"
if omarchy-remove-browser chrome >"$test_tmp/out" 2>&1; then fail "a deleted running browser is refused"; fi
grep -q "Chrome is still running" "$test_tmp/out" || fail "the running browser refusal names it" "$(cat "$test_tmp/out")"
[[ ! -e $TEST_LOG ]] || fail "a refused browser removal drops nothing" "$(cat "$TEST_LOG")"
if omarchy-pkg-drop brave-origin-beta-bin >"$test_tmp/out" 2>&1; then fail "direct package removal refuses a running package"; fi
grep -q "brave-origin-beta-bin is still running" "$test_tmp/out" || fail "the package refusal names the running package" "$(cat "$test_tmp/out")"
[[ ! -e $TEST_LOG ]] || fail "a refused direct package removal drops nothing" "$(cat "$TEST_LOG")"
pass "a deleted running browser is refused through both removal paths"
kill "$browser_pid"
wait "$browser_pid" 2>/dev/null || true
browser_pid=""
cp "$(command -v sleep)" "$test_tmp/browser"
omarchy-remove-browser chrome
grep -qx "pacman -Rns --noconfirm google-chrome" "$TEST_LOG" || fail "a stopped browser package is removed"
pass "a stopped browser package is removed"
rm -f "$TEST_LOG"
"$test_tmp/browser" 30 &
browser_pid=$!
TEST_PREWARM=1 TEST_MAINPID="$browser_pid" TEST_DEFAULT_BROWSER=google-chrome.desktop TEST_CLIENTS='[{"pid": 1, "class": "firefox"}]' omarchy-remove-browser chrome
grep -qx -- "--user stop omarchy-browser-prewarm.service" "$TEST_LOG" && grep -qx "pacman -Rns --noconfirm google-chrome" "$TEST_LOG" && grep -qx -- "--user start omarchy-browser-prewarm.service" "$TEST_LOG" || fail "a hidden prewarm is stopped and restarted even with another browser window open" "$(cat "$TEST_LOG" 2>/dev/null)"
pass "a hidden prewarm is stopped and restarted even with another browser window open"
