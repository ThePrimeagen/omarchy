#!/bin/bash
set -euo pipefail

# shellcheck source=base-test.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

SCRIPT="$ROOT/bin/omarchy-debug"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin"

for cmd in cat comm cp date hostname mktemp mv rm sed sort tail xargs; do
  ln -s "$(command -v "$cmd")" "$work/bin/$cmd"
done
cat >"$work/bin/sudo" <<'STUB'
#!/bin/bash
[[ $1 == dmesg ]] && cat "$DMESG_FIXTURE"
STUB
cat >"$work/bin/journalctl" <<'STUB'
#!/bin/bash
cat "$JOURNAL_FIXTURE"
STUB
printf '%s\n' '#!/bin/bash' 'echo "inxi 3.3.41.1"' >"$work/bin/inxi"
printf '%s\n' '#!/bin/bash' ':' >"$work/bin/pacman"
printf '%s\n' '#!/bin/bash' ':' >"$work/bin/expac"
printf '%s\n' '#!/bin/bash' ':' >"$work/bin/omarchy-battery-status"
chmod +x "$work/bin/sudo" "$work/bin/journalctl" "$work/bin/inxi" "$work/bin/pacman" "$work/bin/expac" "$work/bin/omarchy-battery-status"

dmesg_fixture="$work/dmesg"
cat >"$dmesg_fixture" <<'EOF'
MARKER_DMESG_OK
[UFW BLOCK] IN=wlan0 MAC=aa:bb:cc:dd:ee:ff:11:22:33:44:55:66:08:00 SRC=192.168.1.42 DST=192.168.1.1 PROTO=UDP
wlan0: associate with 9e:11:22:33:44:39
dash mac aa-bb-cc-dd-ee-ff
martian source 192.168.1.5 from 10.0.0.2
peer 2001:db8::1 and ::1
Sep 04 23:55:51 host kernel: Linux version 6.1.9-arch1-2
EOF
journal_fixture="$work/journal"
cat >"$journal_fixture" <<'EOF'
MARKER_JOURNAL_OK
[UFW BLOCK] SRC=192.168.1.42 DST=192.168.1.1
[UFW BLOCK] IN=eth0 MAC=12:34:56:78:9a:bc SRC=10.0.0.9
wlan0: RX AssocResp from 9e:11:22:33:44:39
link fe80::1 and 192.168.1.7
EOF

out=$(DMESG_FIXTURE="$dmesg_fixture" JOURNAL_FIXTURE="$journal_fixture" PATH="$work/bin" "$SCRIPT" --print 2>"$work/stderr")
[[ ! -s $work/stderr ]] || fail "omarchy-debug --print runs without stderr" "$(cat "$work/stderr")"
[[ $out == *MARKER_DMESG_OK* ]] || fail "dmesg marker survives" "$out"
[[ $out == *MARKER_JOURNAL_OK* ]] || fail "journal marker survives" "$out"
! grep -qE 'UFW BLOCK|9e:11:22:33:44:39|aa:bb:cc:dd:ee:ff|aa-bb-cc-dd-ee-ff|12:34:56:78:9a:bc|192\.168\.1\.|10\.0\.0\.|2001:db8::1|fe80::1|::1' <<<"$out" \
  || fail "omarchy-debug redacts UFW, MAC/BSSID, and IP addresses" "$out"
grep -qF 'Sep 04 23:55:51 host kernel: Linux version 6.1.9-arch1-2' <<<"$out" || fail "dmesg timestamps and versions are preserved"
grep -qF 'inxi 3.3.41.1' <<<"$out" || fail "non-log inxi output is not corrupted"
pass "omarchy-debug redacts dmesg and journal network identifiers"
