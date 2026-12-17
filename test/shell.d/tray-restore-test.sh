#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mkdir -p "$test_tmp/bin"
cat >"$test_tmp/bin/busctl" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$BUSCTL_LOG"
case "$*" in
  *NameHasOwner*)
    if [[ -f $BUSCTL_WAIT_FIRST ]]; then
      rm -f "$BUSCTL_WAIT_FIRST"
      echo 'b false'
    else
      echo 'b true'
    fi ;;
  *ListNames*)
    printf '%s\n' '{"type":"as","data":[["org.freedesktop.DBus","org.kde.StatusNotifierItem-app-1","org.kde.StatusNotifierItem-custom-3","org.freedesktop.StatusNotifierItem-old-2","org.kde.StatusNotifierItemHelper"]]}' ;;
  *"tree --list org.kde.StatusNotifierItem-custom-3"*)
    printf '%s\n' / /org/ayatana/NotificationItem/custom ;;
  *"custom-3 /StatusNotifierItem "* | *"custom-3 / "*)
    exit 1 ;;
esac
SH
chmod +x "$test_tmp/bin/busctl"

: >"$test_tmp/calls"
touch "$test_tmp/wait-first"

PATH="$test_tmp/bin:$PATH" \
BUSCTL_LOG="$test_tmp/calls" \
BUSCTL_WAIT_FIRST="$test_tmp/wait-first" \
  "$ROOT/bin/omarchy-tray-restore" || fail "tray restore succeeds"

grep -Fq 'RegisterStatusNotifierItem s org.kde.StatusNotifierItem-app-1' "$test_tmp/calls" ||
  fail "tray restore registers kde StatusNotifierItem names"
grep -Fq 'RegisterStatusNotifierItem s org.freedesktop.StatusNotifierItem-old-2' "$test_tmp/calls" ||
  fail "tray restore registers freedesktop StatusNotifierItem names"
grep -Fq 'RegisterStatusNotifierItem s org.kde.StatusNotifierItem-custom-3/org/ayatana/NotificationItem/custom' "$test_tmp/calls" ||
  fail "tray restore registers items at a custom object path"
! grep -Fq 'StatusNotifierItemHelper' "$test_tmp/calls" ||
  fail "tray restore ignores names without the StatusNotifierItem- prefix"
[[ $(grep -c 'NameHasOwner' "$test_tmp/calls") -eq 2 ]] ||
  fail "tray restore waits for the watcher to own its bus name"
on_completed=$(awk '/Component\.onCompleted: \{/,/^  \}/' "$ROOT/shell/plugins/bar/widgets/Tray.qml")
grep -Fq 'Util.execArgv(["omarchy-tray-restore"])' <<<"$on_completed" ||
  fail "tray widget requests tray restore on startup"
pass "tray restore re-registers already-running tray items"
