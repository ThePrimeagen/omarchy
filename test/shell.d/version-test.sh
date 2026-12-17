#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT
bin=$test_tmp/bin db=$test_tmp/db
mkdir -p "$bin" "$db"
printf '#!/bin/bash\ntouch %q\nexit 1\n' "$test_tmp/pacman-called" >"$bin/pacman"
chmod +x "$bin/pacman"

record() {
  mkdir -p "$db/$1-$2"
  printf '%%NAME%%\n%s\n\n%%VERSION%%\n%s\n' "$1" "$2" >"$db/$1-$2/desc"
}

version() {
  env PATH="$bin:$PATH" OMARCHY_PATH=/usr/share/omarchy OMARCHY_PACMAN_LOCAL_DB="$db" \
    "$ROOT/bin/omarchy-version"
}

record omarchy 4.0.1-1
record omarchy-dev 4.0.2-1
[[ $(version) == "4.0.2-1" ]] || fail "omarchy-dev takes priority over omarchy" "$(version)"
[[ ! -e $test_tmp/pacman-called ]] || fail "omarchy-version reads the local database without starting pacman"
rm -rf "$db"/omarchy-dev-*
[[ $(version) == "4.0.1-1" ]] || fail "omarchy falls back to the release package" "$(version)"
rm -rf "$db"/omarchy-*
record omarchy-1password 1.0.0-1
status=0
output=$(version 2>&1) || status=$?
(( status == 1 )) && [[ -z $output ]] || fail "a lookalike package is not matched as omarchy" "status $status: $output"
pass "omarchy-version reads the local database without matching lookalike packages"
