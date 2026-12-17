#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
mkdir -p "$mock_bin"
cat >"$mock_bin/supergfxctl" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$SUPERGFX_LOG"
case $1 in
  -s)
    [[ ${SUPERGFX_MODES:-} == timeout ]] && exit 124
    printf '%s\n' "${SUPERGFX_MODES:-[Integrated]}"
    ;;
  -m) printf '%s\n' "$2" >"$SUPERGFX_MODE" ;;
  -g) cat "$SUPERGFX_MODE" ;;
esac
SH
cat >"$mock_bin/install" <<'SH'
#!/bin/bash
: >"${!#}"
SH
printf '#!/bin/bash\nexit 0\n' >"$mock_bin/sleep"
chmod +x "$mock_bin"/*

printf '{"mode": "Integrated"}\n' >"$test_tmp/supergfxd.conf"
sed -e "s|/run/omarchy-force-igpu-integrated|$test_tmp/marker|g" \
  -e "s|/etc/supergfxd.conf|$test_tmp/supergfxd.conf|g" \
  -e "s|/usr/bin/supergfxctl|$mock_bin/supergfxctl|g" \
  -e "s|/usr/bin/install|$mock_bin/install|g" \
  "$ROOT/default/systemd/system-sleep/force-igpu" >"$test_tmp/hook"
chmod +x "$test_tmp/hook"

run_hook() {
  : >"$test_tmp/log"
  PATH="$mock_bin:$PATH" SUPERGFX_LOG="$test_tmp/log" \
    SUPERGFX_MODES="${MODES:-[Hybrid Integrated]}" SUPERGFX_MODE="$test_tmp/mode" \
    "$test_tmp/hook" "$1" "${2:-suspend}"
}

# A machine whose supergfxd manages no dGPU skips both halves and clears stale markers.
rm -f "$test_tmp/marker"
MODES='[Integrated]' run_hook pre || fail "pre skips a machine without a dGPU"
[[ ! -e $test_tmp/marker ]] || fail "pre leaves no marker on a machine without a dGPU"
: >"$test_tmp/marker"
MODES='[Integrated]' run_hook post || fail "post skips a machine without a dGPU"
[[ ! -e $test_tmp/marker ]] || fail "post removes a stale marker on a machine without a dGPU"
! grep -q '^-m ' "$test_tmp/log" || fail "no-dGPU machine never requests a GPU switch" "$(cat "$test_tmp/log")"
pass "force-igpu skips machines without a dGPU and clears stale markers"

# Hybrid hardware still switches to Vfio and back on resume.
printf 'Integrated\n' >"$test_tmp/mode"
run_hook pre || fail "pre arms a hybrid machine"
[[ -f $test_tmp/marker ]] || fail "pre creates the restore marker on hybrid hardware"
run_hook post || fail "post restores a hybrid machine"
[[ ! -e $test_tmp/marker && $(cat "$test_tmp/mode") == Integrated ]] || fail "post switches back to Integrated and clears the marker"
grep -qx -- '-m Vfio' "$test_tmp/log" && grep -qx -- '-m Integrated' "$test_tmp/log" ||
  fail "post switches through Vfio to Integrated" "$(cat "$test_tmp/log")"
pass "force-igpu keeps the hybrid restore path"

# A timed-out query must not look like a machine without a dGPU.
: >"$test_tmp/marker"
printf 'Integrated\n' >"$test_tmp/mode"
MODES=timeout run_hook post || fail "post falls back when supergfxctl -s times out"
[[ ! -e $test_tmp/marker && $(cat "$test_tmp/mode") == Integrated ]] ||
  fail "a timed-out query still restores the dGPU and clears the marker" "$(cat "$test_tmp/log")"
grep -qx -- '-m Vfio' "$test_tmp/log" || fail "a timed-out query still switches to Vfio" "$(cat "$test_tmp/log")"
pass "a timed-out supergfxctl query falls back to restoring the dGPU"

# Idle post runs do not query supergfxd at all.
rm -f "$test_tmp/marker"
run_hook post || fail "post without a marker is a no-op"
[[ ! -s $test_tmp/log ]] || fail "post without a marker skips supergfxctl entirely" "$(cat "$test_tmp/log")"
pass "post without a marker never queries supergfxd"
