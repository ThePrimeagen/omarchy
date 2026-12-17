#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin" "$tmp/artifacts"
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/grim"
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/tesseract"
chmod +x "$tmp/bin/grim" "$tmp/bin/tesseract"

acceptance_run() {
  (
    set -euo pipefail
    export PATH="$tmp/bin:$PATH"
    export OMARCHY_ACCEPTANCE_DIR="$tmp/artifacts"
    source "$ROOT/test/acceptance.d/base-test.sh"
    eval "$1"
  )
}

status=0
out=$(acceptance_run 'screenshot success-check' 2>&1) || status=$?
(( status == 0 )) || fail "screenshot does not abort callers on a failed capture"
[[ $out == *grim* ]] || fail "screenshot names a grim failure" "output: $out"

status=0
out=$(acceptance_run 'screen_contains "absent text"' 2>&1) || status=$?
(( status != 0 )) || fail "screen_contains fails when grim fails"
[[ $out == *grim* ]] || fail "screen_contains names a grim failure" "output: $out"

status=0
out=$(acceptance_run 'fail "sample failure"' 2>&1) || status=$?
(( status != 0 )) || fail "fail exits non-zero"
[[ $out == *"not ok - sample failure"* ]] || fail "fail prints not ok when grim fails" "output: $out"
[[ $out == *grim* ]] || fail "fail reports the missing failure screenshot" "output: $out"

status=0
out=$(acceptance_run 'wait_until "screen check" 1 screen_contains "absent text"' 2>&1) || status=$?
(( status != 0 )) || fail "wait_until times out when grim fails"
[[ $out == *"not ok - screen check"* ]] || fail "wait_until prints not ok on timeout" "output: $out"
[[ $out == *grim* ]] || fail "wait_until timeout names the grim failure" "output: $out"

pass "acceptance helpers report grim capture failures"
