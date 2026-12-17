#!/bin/bash

source "$(dirname "$0")/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
hyprctl_log="$test_tmp/hyprctl.log"
mkdir -p "$mock_bin"

cat >"$mock_bin/hyprctl" <<'SH'
#!/bin/bash

if [[ $1 == "clients" ]]; then
  default_clients='[{"address":"0xabc"},{"address":"0xdef"}]'
  printf '%s\n' "${TEST_CLIENTS:-$default_clients}"
else
  printf '%s\n' "$*" >>"$HYPRCTL_LOG"
fi
SH
chmod +x "$mock_bin/hyprctl"

PATH="$mock_bin:$PATH" HYPRCTL_LOG="$hyprctl_log" "$ROOT/bin/omarchy-hyprland-window-close-all"

expected_log="$test_tmp/expected.log"
cat >"$expected_log" <<'EOF'
--batch dispatch hl.dsp.window.close({ window = "address:0xabc" }) ; dispatch hl.dsp.window.close({ window = "address:0xdef" })
dispatch o.workspaces.focus(1)
EOF

diff -u "$expected_log" "$hyprctl_log" || fail "close-all batches window closes with the Lua dispatcher"
pass "close-all batches window closes with the Lua dispatcher"

export PATH="$mock_bin:$PATH" HYPRCTL_LOG="$hyprctl_log"
sleep 0.2 &
first_pid=$!
sleep 0.4 &
second_pid=$!
export TEST_CLIENTS="[{\"address\":\"0xabc\",\"pid\":$first_pid},{\"address\":\"0xdef\",\"pid\":$second_pid},{\"address\":\"0x123\",\"pid\":$first_pid}]"
timeout 1s "$ROOT/bin/omarchy-hyprland-window-close-all" --wait || fail "waiting succeeds"
! kill -0 "$first_pid" 2>/dev/null || fail "wait includes first application"
! kill -0 "$second_pid" 2>/dev/null || fail "wait includes last application"
pass "wait follows application exits, including multiple windows from one process"

# A desktop without clients must not start an unfiltered process wait.
TEST_CLIENTS='[]' timeout 1s "$ROOT/bin/omarchy-hyprland-window-close-all" --wait || fail "empty desktop exits immediately"
pass "empty desktop exits immediately"

TEST_CLIENTS="[{\"address\":\"0xabc\",\"pid\":$first_pid},{\"address\":\"0xdef\",\"pid\":0},{\"address\":\"0x123\"}]" timeout 1s "$ROOT/bin/omarchy-hyprland-window-close-all" --wait || fail "already exited and missing PIDs succeed"
pass "already exited and missing PIDs succeed"

: >"$hyprctl_log"
sleep 5 &
multi_pid=$!
sleep 0.2 &
single_pid=$!
TEST_CLIENTS="[{\"address\":\"0xaaa\",\"pid\":$multi_pid},{\"address\":\"0xbbb\",\"pid\":$multi_pid},{\"address\":\"0xccc\",\"pid\":$single_pid}]" timeout 1s "$ROOT/bin/omarchy-hyprland-window-close-all" --wait || fail "multi-window process quits when asked"
! kill -0 "$multi_pid" 2>/dev/null || fail "multi-window process receives SIGTERM instead of per-window closes"
cat >"$expected_log" <<'EOF'
--batch dispatch hl.dsp.window.close({ window = "address:0xccc" })
dispatch o.workspaces.focus(1)
EOF
diff -u "$expected_log" "$hyprctl_log" || fail "multi-window process windows are left to the process, other windows still close"
pass "wait asks a multi-window process to quit as a whole"
kill "$single_pid" 2>/dev/null
wait "$single_pid" 2>/dev/null || true

: >"$hyprctl_log"
sleep 0.01 &
gone_pid=$!
wait "$gone_pid"
TEST_CLIENTS="[{\"address\":\"0xaaa\",\"pid\":$gone_pid},{\"address\":\"0xbbb\",\"pid\":$gone_pid}]" timeout 1s "$ROOT/bin/omarchy-hyprland-window-close-all" --wait || fail "a failed SIGTERM still finishes"
cat >"$expected_log" <<'EOF'
--batch dispatch hl.dsp.window.close({ window = "address:0xaaa" }) ; dispatch hl.dsp.window.close({ window = "address:0xbbb" })
dispatch o.workspaces.focus(1)
EOF
diff -u "$expected_log" "$hyprctl_log" || fail "a failed SIGTERM falls back to per-window closes"
pass "a failed SIGTERM closes its windows individually"

: >"$hyprctl_log"
flag="$test_tmp/terminated"
ready="$test_tmp/ready"
bash -c 'trap "touch \"$1\"" TERM; : >"$2"; sleep 0.4 & wait "$!"' _ "$flag" "$ready" &
signaled_pid=$!
while [[ ! -e $ready ]]; do sleep 0.01; done
TEST_CLIENTS="[{\"address\":\"0xaaa\",\"pid\":$signaled_pid},{\"address\":\"0xbbb\",\"pid\":$signaled_pid}]" OMARCHY_ALREADY_SIGNALED_PIDS="$signaled_pid" timeout 1s "$ROOT/bin/omarchy-hyprland-window-close-all" --wait || fail "an already signalled process is waited for"
[[ ! -e $flag ]] || fail "an already signalled process is not sent a second SIGTERM"
[[ $(<"$hyprctl_log") == "dispatch o.workspaces.focus(1)" ]] || fail "an already signalled process keeps its windows"
pass "wait does not signal or close an already signalled process twice"
wait "$signaled_pid" 2>/dev/null || true
