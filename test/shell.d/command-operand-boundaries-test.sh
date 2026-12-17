#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

export OMARCHY_PATH="$ROOT"

if "$ROOT/bin/omarchy-cmd-present" -p; then
  fail "cmd-present treats an option-shaped command name literally"
fi
pass "cmd-present treats an option-shaped command name literally"

"$ROOT/bin/omarchy-cmd-missing" -p ||
  fail "cmd-missing treats an option-shaped command name literally"
pass "cmd-missing treats an option-shaped command name literally"

"$ROOT/bin/omarchy-cmd-present" bash || fail "cmd-present still finds an ordinary command"
pass "cmd-present still finds an ordinary command"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
mkdir -p "$mock_bin"

cat >"$mock_bin/pacman" <<'STUB'
#!/bin/bash

if [[ -n ${OMARCHY_TEST_PACKAGE_CALLS:-} ]]; then
  {
    printf 'pacman'
    printf ' <%s>' "$@"
    printf '\n'
  } >>"$OMARCHY_TEST_PACKAGE_CALLS"
fi

if [[ $1 == "-S" ]]; then
  exit 0
elif [[ $1 != "-Q" ]]; then
  exit 2
fi
shift

if [[ -n ${OMARCHY_TEST_PACKAGE_CALLS:-} ]]; then
  exit 0
elif [[ ${1:-} == "--" ]]; then
  shift
  [[ ${1:-} == "installed" ]]
elif [[ ${1:-} == "--help" ]]; then
  exit 0
else
  [[ ${1:-} == "installed" ]]
fi
STUB
chmod +x "$mock_bin/pacman"

if PATH="$mock_bin:$PATH" "$ROOT/bin/omarchy-pkg-present" --help; then
  fail "pkg-present treats an option-shaped package name literally"
fi
pass "pkg-present treats an option-shaped package name literally"

PATH="$mock_bin:$PATH" "$ROOT/bin/omarchy-pkg-missing" --help ||
  fail "pkg-missing treats an option-shaped package name literally"
pass "pkg-missing treats an option-shaped package name literally"

PATH="$mock_bin:$PATH" "$ROOT/bin/omarchy-pkg-present" installed ||
  fail "pkg-present still finds an installed package"
pass "pkg-present still finds an installed package"

package_calls="$test_tmp/package-calls"
cat >"$mock_bin/omarchy-pkg-missing" <<'STUB'
#!/bin/bash

exit 0
STUB
cat >"$mock_bin/sudo" <<'STUB'
#!/bin/bash

exec "$@"
STUB
cat >"$mock_bin/yay" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_PACKAGE_CALLS:?}"
{
  printf 'yay'
  printf ' <%s>' "$@"
  printf '\n'
} >>"$OMARCHY_TEST_PACKAGE_CALLS"
STUB
chmod +x "$mock_bin/omarchy-pkg-missing" "$mock_bin/sudo" "$mock_bin/yay"

: >"$package_calls"
PATH="$mock_bin:$ROOT/bin:$PATH" OMARCHY_TEST_PACKAGE_CALLS="$package_calls" \
  "$ROOT/bin/omarchy-pkg-add" --hookdir=/tmp/hooks

grep -Fx 'pacman <-S> <--noconfirm> <--needed> <--> <--hookdir=/tmp/hooks>' "$package_calls" >/dev/null ||
  fail "pkg-add separates package operands from pacman options" "$(<"$package_calls")"
grep -Fx 'pacman <-Q> <--> <--hookdir=/tmp/hooks>' "$package_calls" >/dev/null ||
  fail "pkg-add verifies an option-shaped package name literally" "$(<"$package_calls")"
pass "pkg-add keeps option-shaped package names out of pacman option parsing"

: >"$package_calls"
PATH="$mock_bin:$ROOT/bin:$PATH" OMARCHY_TEST_PACKAGE_CALLS="$package_calls" \
  "$ROOT/bin/omarchy-pkg-aur-add" --hookdir=/tmp/hooks

grep -Fx 'yay <-S> <--noconfirm> <--needed> <--> <--hookdir=/tmp/hooks>' "$package_calls" >/dev/null ||
  fail "pkg-aur-add separates package operands from yay options" "$(<"$package_calls")"
grep -Fx 'pacman <-Q> <--> <--hookdir=/tmp/hooks>' "$package_calls" >/dev/null ||
  fail "pkg-aur-add verifies an option-shaped package name literally" "$(<"$package_calls")"
pass "pkg-aur-add keeps option-shaped package names out of package-manager option parsing"

cat >"$mock_bin/grep" <<'STUB'
#!/bin/bash

if [[ $1 != "-qi" ]]; then
  exit 2
fi
shift

if [[ ${1:-} == "--help" ]]; then
  exit 0
elif [[ ${1:-} == "--" ]]; then
  shift
fi
[[ ${1:-} == "known-hardware" ]]
STUB
chmod +x "$mock_bin/grep"

if PATH="$mock_bin:$PATH" "$ROOT/bin/omarchy-hw-match" --help; then
  fail "hw-match treats an option-shaped hardware pattern literally"
fi
pass "hw-match treats an option-shaped hardware pattern literally"

PATH="$mock_bin:$PATH" "$ROOT/bin/omarchy-hw-match" known-hardware ||
  fail "hw-match still accepts an ordinary hardware pattern"
pass "hw-match still accepts an ordinary hardware pattern"

pkill_calls="$test_tmp/pkill-calls"
cat >"$mock_bin/pkill" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_PKILL_CALLS:?}"
printf '<%s>\n' "$@" >"$OMARCHY_TEST_PKILL_CALLS"
STUB
cat >"$mock_bin/setsid" <<'STUB'
#!/bin/bash

if [[ -n ${OMARCHY_TEST_SETSID_CALLS:-} ]]; then
  : >"$OMARCHY_TEST_SETSID_CALLS"
  [[ -n ${OMARCHY_TEST_PGREP_STATE:-} ]] &&
    printf 'pgrep-calls=%s\n' "$(<"$OMARCHY_TEST_PGREP_STATE")" >>"$OMARCHY_TEST_SETSID_CALLS"
  printf '<%s>\n' "$@" >>"$OMARCHY_TEST_SETSID_CALLS"
fi
exit 0
STUB
chmod +x "$mock_bin/pkill" "$mock_bin/setsid"

cat >"$mock_bin/pgrep" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_PGREP_STATE:=/dev/null}"
calls=0
[[ -f $OMARCHY_TEST_PGREP_STATE ]] && read -r calls <"$OMARCHY_TEST_PGREP_STATE"
calls=$((calls + 1))
printf '%s\n' "$calls" >"$OMARCHY_TEST_PGREP_STATE"
if (( calls <= ${OMARCHY_TEST_PGREP_ALIVE_CALLS:-0} )); then
  printf '%s\n' "${OMARCHY_TEST_PGREP_PID:-999999999}"
  exit 0
fi
exit 1
STUB
cat >"$mock_bin/sleep" <<'STUB'
#!/bin/bash

exit 0
STUB
chmod +x "$mock_bin/pgrep" "$mock_bin/sleep"

PATH="$mock_bin:$PATH" OMARCHY_TEST_PKILL_CALLS="$pkill_calls" \
  "$ROOT/bin/omarchy-restart-app" "-9 kitty"

pkill_argv=$(<"$pkill_calls")
[[ $pkill_argv == $'<-x>\n<-->\n<-9 kitty>' ]] ||
  fail "restart-app treats the application name as one literal pkill pattern" "$pkill_argv"
pass "restart-app treats the application name as one literal pkill pattern"

restart_setsid_calls="$test_tmp/restart-setsid-calls"
restart_pgrep_state="$test_tmp/restart-pgrep-calls"
restart_app() {
  printf '0\n' >"$restart_pgrep_state"
  rm -f "$restart_setsid_calls"
  : >"$pkill_calls"
  PATH="$mock_bin:$PATH" OMARCHY_TEST_PKILL_CALLS="$pkill_calls" \
    OMARCHY_TEST_SETSID_CALLS="$restart_setsid_calls" \
    OMARCHY_TEST_PGREP_STATE="$restart_pgrep_state" \
    OMARCHY_TEST_PGREP_ALIVE_CALLS="$1" OMARCHY_TEST_PGREP_PID="${2:-$$}" \
    "$ROOT/bin/omarchy-restart-app" "-9 kitty" || return
  for _ in {1..50}; do grep -qx '<omarchy-launch-app>' "$restart_setsid_calls" 2>/dev/null && break; sleep 0.01; done
}

restart_app 2
[[ $(<"$restart_pgrep_state") == 4 ]] ||
  fail "restart-app waits for the old process to stop before relaunching" "$(<"$restart_pgrep_state")"
[[ $(<"$restart_setsid_calls") == $'pgrep-calls=4\n<omarchy-launch-app>\n<-->\n<-9 kitty>' ]] ||
  fail "restart-app relaunches after the old process stops" "$(<"$restart_setsid_calls")"
pass "restart-app waits for the old process to stop before relaunching"

restart_app 51 || fail "restart-app relaunches when the wait times out"
[[ $(<"$pkill_calls") == $'<-KILL>\n<-x>\n<-->\n<-9 kitty>' ]] ||
  fail "restart-app escalates to SIGKILL when the old process will not stop" "$(<"$pkill_calls")"
[[ -s $restart_setsid_calls ]] || fail "restart-app relaunches after escalating to SIGKILL"
pass "restart-app escalates to SIGKILL and relaunches when the wait times out"

zombie_pid_file="$test_tmp/zombie-pid"
bash -c 'sleep 0.1 & printf "%s\n" "$!" >"$1"; exec sleep 30' _ "$zombie_pid_file" &
zombie_parent=$!
zombie_pid="" zombie_stat=""
for _ in {1..50}; do
  [[ -s $zombie_pid_file ]] || { sleep 0.01; continue; }
  zombie_pid=$(<"$zombie_pid_file")
  read -r zombie_stat 2>/dev/null <"/proc/$zombie_pid/stat" || true
  [[ ${zombie_stat##*) } == Z* ]] && break
  sleep 0.01
done
[[ -n $zombie_pid && ${zombie_stat##*) } == Z* ]] || fail "test created a zombie process"
restart_app 100 "$zombie_pid"
kill "$zombie_parent" 2>/dev/null || true
wait "$zombie_parent" 2>/dev/null || true
[[ $(<"$restart_pgrep_state") == 2 ]] ||
  fail "restart-app ignores a zombie match while waiting" "$(<"$restart_pgrep_state")"
[[ -s $restart_setsid_calls ]] || fail "restart-app relaunches when only a zombie matches"
pass "restart-app ignores zombies when waiting for the old process"
rm -f "$mock_bin/pgrep" "$mock_bin/sleep"

fake_home="$test_tmp/home"
editor_calls="$test_tmp/editor-calls"
mkdir -p "$fake_home/.local/state/omarchy/defaults"
printf 'nvim\n' >"$fake_home/.local/state/omarchy/defaults/editor"

cat >"$mock_bin/nvim" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_EDITOR_CALLS:?}"
printf '<%s>\n' "$@" >"$OMARCHY_TEST_EDITOR_CALLS"
STUB
chmod +x "$mock_bin/nvim"

HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" OMARCHY_TEST_EDITOR_CALLS="$editor_calls" \
  "$ROOT/bin/omarchy-launch-editor" --inline -cquit

editor_argv=$(<"$editor_calls")
[[ $editor_argv == $'<-->\n<-cquit>' ]] ||
  fail "launch-editor separates an option-shaped path from editor options" "$editor_argv"
pass "launch-editor separates an option-shaped path from editor options"

cat >"$mock_bin/omarchy-launch-tui" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_EDITOR_CALLS:?}"
printf '<%s>\n' "$@" >"$OMARCHY_TEST_EDITOR_CALLS"
STUB
chmod +x "$mock_bin/omarchy-launch-tui"

HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" OMARCHY_TEST_EDITOR_CALLS="$editor_calls" \
  "$ROOT/bin/omarchy-launch-editor" -cquit

editor_argv=$(<"$editor_calls")
[[ $editor_argv == $'<nvim>\n<-->\n<-cquit>' ]] ||
  fail "launch-editor separates a terminal editor path from editor options" "$editor_argv"
pass "launch-editor separates a terminal editor path from editor options"

setsid_calls="$test_tmp/setsid-calls"
printf 'code\n' >"$fake_home/.local/state/omarchy/defaults/editor"
cat >"$mock_bin/code" <<'STUB'
#!/bin/bash

exit 0
STUB
chmod +x "$mock_bin/code"

HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" WAYLAND_DISPLAY=wayland-1 OMARCHY_TEST_SETSID_CALLS="$setsid_calls" \
  "$ROOT/bin/omarchy-launch-editor" -cquit

setsid_argv=$(<"$setsid_calls")
[[ $setsid_argv == $'<omarchy-launch-app>\n<-->\n<code>\n<-->\n<-cquit>' ]] ||
  fail "launch-editor separates a graphical editor path from editor options" "$setsid_argv"
pass "launch-editor separates a graphical editor path from editor options"

# Plain, the default without a saved choice, runs inline for $EDITOR so the
# caller waits for its window, and falls back to Neovim without a display.
rm -f "$fake_home/.local/state/omarchy/defaults/editor"
cat >"$mock_bin/plain" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_EDITOR_CALLS:?}"
printf '<plain>\n' >"$OMARCHY_TEST_EDITOR_CALLS"
printf '<%s>\n' "$@" >>"$OMARCHY_TEST_EDITOR_CALLS"
STUB
chmod +x "$mock_bin/plain"

HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" WAYLAND_DISPLAY=wayland-1 OMARCHY_TEST_EDITOR_CALLS="$editor_calls" \
  "$ROOT/bin/omarchy-launch-editor" --inline -cquit
editor_argv=$(<"$editor_calls")
[[ $editor_argv == $'<plain>\n<-->\n<-cquit>' ]] ||
  fail "launch-editor runs Plain inline as the default editor" "$editor_argv"

HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" WAYLAND_DISPLAY=wayland-1 OMARCHY_TEST_SETSID_CALLS="$setsid_calls" \
  "$ROOT/bin/omarchy-launch-editor" -cquit
setsid_argv=$(<"$setsid_calls")
[[ $setsid_argv == $'<omarchy-launch-app>\n<-->\n<plain>\n<-->\n<-cquit>' ]] ||
  fail "launch-editor opens Plain as an app when not inline" "$setsid_argv"

cat >"$mock_bin/vi" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_EDITOR_CALLS:?}"
printf '<vi>\n' >"$OMARCHY_TEST_EDITOR_CALLS"
printf '<%s>\n' "$@" >>"$OMARCHY_TEST_EDITOR_CALLS"
STUB
chmod +x "$mock_bin/vi"

env -u WAYLAND_DISPLAY HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" OMARCHY_TEST_EDITOR_CALLS="$editor_calls" \
  "$ROOT/bin/omarchy-launch-editor" --inline -cquit
editor_argv=$(<"$editor_calls")
[[ $editor_argv == $'<vi>\n<-->\n<-cquit>' ]] ||
  fail "launch-editor uses vi for Plain without a display" "$editor_argv"

# --terminal keeps the edit in the calling terminal: a window editor gives way
# to vi, while a terminal editor is kept.
HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" WAYLAND_DISPLAY=wayland-1 OMARCHY_TEST_EDITOR_CALLS="$editor_calls" \
  "$ROOT/bin/omarchy-launch-editor" --terminal -cquit
editor_argv=$(<"$editor_calls")
[[ $editor_argv == $'<vi>\n<-->\n<-cquit>' ]] ||
  fail "launch-editor --terminal uses vi in place of Plain" "$editor_argv"

printf 'nvim\n' >"$fake_home/.local/state/omarchy/defaults/editor"
HOME="$fake_home" PATH="$mock_bin:$ROOT/bin:$PATH" WAYLAND_DISPLAY=wayland-1 OMARCHY_TEST_EDITOR_CALLS="$editor_calls" \
  "$ROOT/bin/omarchy-launch-editor" --terminal -cquit
editor_argv=$(<"$editor_calls")
[[ $editor_argv == $'<-->\n<-cquit>' ]] ||
  fail "launch-editor --terminal keeps a terminal editor inline" "$editor_argv"
rm -f "$mock_bin/vi" "$fake_home/.local/state/omarchy/defaults/editor"
pass "launch-editor defaults to Plain, inline for \$EDITOR, and vi without a display or with --terminal"

hook_calls="$test_tmp/hook-calls"
hook_home="$test_tmp/hook-home"
printf '#!/bin/bash\n' >"$test_tmp/--help"
cat >"$mock_bin/basename" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_HOOK_CALLS:?}"
{
  printf 'basename'
  printf ' <%s>' "$@"
  printf '\n'
} >>"$OMARCHY_TEST_HOOK_CALLS"
printf 'literal-hook\n'
STUB
cat >"$mock_bin/cp" <<'STUB'
#!/bin/bash

: "${OMARCHY_TEST_HOOK_CALLS:?}"
{
  printf 'cp'
  printf ' <%s>' "$@"
  printf '\n'
} >>"$OMARCHY_TEST_HOOK_CALLS"
STUB
for command in mkdir chmod; do
  printf '#!/bin/bash\nexit 0\n' >"$mock_bin/$command"
done
chmod +x "$mock_bin/basename" "$mock_bin/cp" "$mock_bin/mkdir" "$mock_bin/chmod"

: >"$hook_calls"
(
  cd -- "$test_tmp"
  HOME="$hook_home" PATH="$mock_bin:$PATH" OMARCHY_TEST_HOOK_CALLS="$hook_calls" \
    "$ROOT/bin/omarchy-hook-install" post-update --help >/dev/null
)

hook_argv=$(<"$hook_calls")
expected_hook_argv=$'basename <--> <--help>\ncp <--> <--help> <'"$hook_home"'/.config/omarchy/hooks/post-update.d/literal-hook>'
[[ $hook_argv == $expected_hook_argv ]] ||
  fail "hook-install treats its source file as an operand" "$hook_argv"
pass "hook-install treats its source file as an operand"
