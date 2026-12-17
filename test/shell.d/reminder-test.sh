#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home"
export HOME="$tmp/home" XDG_STATE_HOME="$tmp/home/state" PATH="$tmp/bin:$ROOT/bin:$PATH"
log="$tmp/log"
for c in omarchy-i18n omarchy-notification-send omarchy-shell; do
  printf '#!/bin/bash\nexit 0\n' >"$tmp/bin/$c" && chmod +x "$tmp/bin/$c"
done
printf '#!/bin/bash\nexit 1\n' >"$tmp/bin/systemctl"
printf '#!/bin/bash\n[[ ${1:-} == "+%%s" ]] && { echo 1000000; exit; }\nexec /bin/date "$@"\n' >"$tmp/bin/date"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >>"%s"\n[[ $* == *omarchy-reminder-10m-1000000* ]] && exit 1\nexit 0\n' "$log" >"$tmp/bin/systemd-run"
chmod +x "$tmp/bin/systemctl" "$tmp/bin/date" "$tmp/bin/systemd-run"

"$ROOT/bin/omarchy-reminder" 5 "persist me"
dir="$XDG_STATE_HOME/omarchy/reminders"
[[ $(<"$dir/omarchy-reminder-5m-1000000.message") == "persist me" ]] || fail "sets persist custom message under XDG_STATE_HOME"
grep -q -- '--on-active=300s.*--unit=omarchy-reminder-5m-1000000' "$log" || fail "sets schedule from duration in seconds"
rm -f "$dir"/*.message
: >"$log"
printf 'future' >"$dir/omarchy-reminder-10m-1000000.message"
printf '' >"$dir/omarchy-reminder-10m-500000.message"
printf 'later' >"$dir/omarchy-reminder-20m-1000000.message"
"$ROOT/bin/omarchy-reminder" restore
grep -q -- '--on-active=1s.*--unit=omarchy-reminder-10m-500000' "$log" || fail "restore fires overdue reminders"
grep -q -- '--on-active=1200s.*--unit=omarchy-reminder-20m-1000000' "$log" || fail "restore continues after a scheduling failure"
[[ -f $dir/omarchy-reminder-10m-500000.message ]] || fail "restore keeps message for the timer payload"
pass "reminder persistence and restore"
