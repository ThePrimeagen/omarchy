#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
home="$tmp/home" root="$tmp/root" stub="$tmp/bin"
mkdir -p "$home" "$root/default" "$root/migrations" "$stub"
printf '#!/bin/bash\n' >"$stub/omarchy-notification-dismiss"
printf '#!/bin/bash\nprintf "restart\\n" >>"$RESTART_LOG"\n' >"$stub/omarchy-restart-xcompose"
chmod +x "$stub/"*
run() { HOME="$home" OMARCHY_PATH="$root" RESTART_LOG="$tmp/restarts" PATH="$stub:$ROOT/bin:$PATH" "$@"; }
printf 'include "%%L"\n# initial\n' >"$root/default/xcompose"
printf 'include "/usr/share/omarchy/default/xcompose"\n# keep\n' >"$home/.XCompose"
run "$ROOT/bin/omarchy-refresh-xcompose"
cmp -s "$root/default/xcompose" "$home/.config/xcompose/omarchy-default" ||
  fail "refresh-xcompose seeds the include copy from the packaged table"
grep -Fxq 'include "%H/.config/xcompose/omarchy-default"' "$home/.XCompose" &&
  grep -Fxq '# keep' "$home/.XCompose" ||
  fail "refresh-xcompose rewrites only the absolute include" "$(cat "$home/.XCompose")"
pass "refresh-xcompose seeds the copy and rewrites only the absolute include"
printf 'include "%%L"\n# updated\n' >"$root/default/xcompose"
run "$ROOT/bin/omarchy-refresh-xcompose"
grep -Fxq '# updated' "$home/.config/xcompose/omarchy-default" ||
  fail "refresh-xcompose replaces a stale copy when the packaged table changes"
pass "refresh-xcompose refreshes the copy when the packaged table changes"
mv "$home/.XCompose" "$home/managed.XCompose"
ln -s "$home/managed.XCompose" "$home/.XCompose"
printf 'include "/usr/share/omarchy/default/xcompose"\n' >"$home/managed.XCompose"
run "$ROOT/bin/omarchy-refresh-xcompose"
[[ -L $home/.XCompose ]] || fail "refresh-xcompose preserves a symlinked ~/.XCompose"
grep -Fxq 'include "%H/.config/xcompose/omarchy-default"' "$home/managed.XCompose" ||
  fail "refresh-xcompose writes through a symlinked ~/.XCompose"
pass "refresh-xcompose writes through a symlinked ~/.XCompose"
rm "$root/default/xcompose"
printf 'include "/usr/share/omarchy/default/xcompose"\n' >"$home/managed.XCompose"
run "$ROOT/bin/omarchy-refresh-xcompose"
grep -Fxq 'include "/usr/share/omarchy/default/xcompose"' "$home/managed.XCompose" ||
  fail "refresh-xcompose leaves the include alone when the package table is missing"
pass "refresh-xcompose cannot point at a missing copy"
printf 'include "%%L"\n# migrated\n' >"$root/default/xcompose"
rm -rf "$home/.config/xcompose"
run "$ROOT/bin/omarchy-migrate" >/dev/null
grep -Fxq '# migrated' "$home/.config/xcompose/omarchy-default" ||
  fail "omarchy-migrate refreshes the copy without pending migrations"
pass "omarchy-migrate keeps the copy current on updates"
run env OMARCHY_USER_NAME="Test User" OMARCHY_USER_EMAIL="test@example.com" \
  bash "$ROOT/install/user/xcompose.sh"
grep -Fxq 'include "%H/.config/xcompose/omarchy-default"' "$home/.XCompose" ||
  fail "installer writes a home-relative XCompose include" "$(cat "$home/.XCompose")"
pass "installer writes a home-relative XCompose include"
