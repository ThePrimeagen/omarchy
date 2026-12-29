#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT
mkdir -p "$TMPDIR/home" "$TMPDIR/bin"
calls="$TMPDIR/calls"

cat >"$TMPDIR/bin/omarchy-shell" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$OMARCHY_TEST_CALLS"
printf 'ok\n'
SH
chmod +x "$TMPDIR/bin/omarchy-shell"

run_enable() {
  HOME="$TMPDIR/home" \
    OMARCHY_PATH="$ROOT" \
    OMARCHY_TEST_CALLS="$calls" \
    PATH="$TMPDIR/bin:$ROOT/bin:$PATH" \
    omarchy-plugin-enable "$@"
}

run_enable omarchy.active-window --section right >/dev/null
grep -Fqx 'shell enablePlugin omarchy.active-window {"section":"right"}' "$calls" ||
  fail "plugin enable did not combine activation and placement"
pass "plugin enable combines activation and placement in one shell mutation"

run_enable omarchy.clock --before omarchy.weather >/dev/null
grep -Fqx 'shell enablePlugin omarchy.clock {"before":"omarchy.weather"}' "$calls" ||
  fail "plugin enable did not preserve relative placement"
pass "plugin enable forwards relative placement"

run_enable omarchy.dropbox >/dev/null
grep -Fqx 'shell enablePlugin omarchy.dropbox {}' "$calls" ||
  fail "plugin enable did not use manifest-default placement"
pass "plugin enable leaves default placement to the registry"

if run_enable omarchy.bar --section right >/dev/null 2>&1; then
  fail "plugin enable accepted placement for a full bar"
fi
pass "plugin enable rejects placement for full bars"

: >"$calls"
if output=$(run_enable --bogus-flag 2>&1); then
  fail "plugin enable accepted an unknown long option"
fi
[[ $output == *"unknown option: --bogus-flag"* ]] ||
  fail "plugin enable did not report an unknown long option" "$output"
if output=$(run_enable -x 2>&1); then
  fail "plugin enable accepted an unknown short option"
fi
[[ $output == *"unknown option: -x"* ]] ||
  fail "plugin enable did not report an unknown short option" "$output"
if output=$(run_enable --bogus-flag --section right 2>&1); then
  fail "plugin enable accepted an unknown option before placement"
fi
[[ $output == *"unknown option: --bogus-flag"* && ! -s $calls ]] ||
  fail "plugin enable did not reject --bogus-flag before calling enablePlugin" "$output"
if output=$(run_enable --section right 2>&1); then
  fail "plugin enable accepted --section without a plugin id"
fi
[[ $output == *"plugin id is required"* && ! -s $calls ]] ||
  fail "plugin enable did not require a plugin id before --section" "$output"
if output=$(run_enable omarchy.clock -x 2>&1); then
  fail "plugin enable accepted a short unknown placement option"
fi
[[ $output == *"unknown placement option: -x"* && ! -s $calls ]] ||
  fail "plugin enable did not reject -x as an unknown placement option" "$output"
pass "plugin enable rejects unknown options and missing plugin ids"
