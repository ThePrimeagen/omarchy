#!/bin/bash
set -euo pipefail

# shellcheck source=base-test.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

SCRIPT="$ROOT/bin/omarchy-upload-log"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin"

# Minimal PATH containing standard utilities + curl stub, deliberately omitting
# omarchy-cmd-present (matches omarchy-settings installed without omarchy).
for cmd in bash cat cmp cp date mktemp rm sed stat uname; do
  ln -s "$(command -v "$cmd")" "$work/bin/$cmd"
done
cat >"$work/bin/curl" <<'STUB'
#!/bin/bash
for arg in "$@"; do
  [[ $arg == file=@* ]] && cp "${arg#file=@}" "$WORK_DIR/uploaded-log"
done
echo "https://logs.omarchy.org/test-id"
STUB
cat >"$work/bin/journalctl" <<'STUB'
#!/bin/bash
echo "sample boot log line"
echo "[UFW BLOCK] IN=wlan0 MAC=aa:bb:cc:dd:ee:ff:11:22:33:44:55:66:08:00 SRC=192.168.1.42 DST=192.168.1.1"
echo "wlan0: associate with 9e:11:22:33:44:39"
STUB
chmod +x "$work/bin/curl" "$work/bin/journalctl"

# 1. Without fastfetch and without omarchy-cmd-present: must not emit command-not-found.
err="$work/stderr-nofastfetch"
out=$(WORK_DIR="$work" PATH="$work/bin" "$SCRIPT" this-boot 2>"$err")
[[ ! -s $err ]] || fail "omarchy-upload-log runs without stderr when fastfetch is absent" "$(cat "$err")"
[[ $out == *"https://logs.omarchy.org/test-id"* ]] || fail "omarchy-upload-log uploads without fastfetch" "$out"
grep -qF 'sample boot log line' "$work/uploaded-log" || fail "omarchy-upload-log keeps boot log lines"
! grep -qE 'UFW BLOCK|9e:11:22:33:44:39|aa:bb:cc:dd:ee:ff|192\.168\.1\.' "$work/uploaded-log" || fail "omarchy-upload-log scrubs boot logs"
pass "omarchy-upload-log succeeds without omarchy-cmd-present or fastfetch"

# 2. With fastfetch present and omarchy-cmd-present absent: must invoke fastfetch.
cat >"$work/bin/fastfetch" <<'STUB'
#!/bin/bash
echo "FASTFETCH_CALLED" >"$WORK_DIR/fastfetch.ran"
echo "OS: Omarchy"
STUB
chmod +x "$work/bin/fastfetch"
err="$work/stderr-fastfetch"
out=$(WORK_DIR="$work" PATH="$work/bin" "$SCRIPT" this-boot 2>"$err")
[[ ! -s $err ]] || fail "omarchy-upload-log runs without stderr when fastfetch is present" "$(cat "$err")"
[[ -f $work/fastfetch.ran ]] || fail "fastfetch was invoked when present on PATH"
[[ $out == *"https://logs.omarchy.org/test-id"* ]] || fail "omarchy-upload-log uploads with fastfetch" "$out"
pass "omarchy-upload-log uses fastfetch when available without omarchy-cmd-present"
