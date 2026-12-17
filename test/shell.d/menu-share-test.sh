#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
clipboard_file=""
cleanup() {
  [[ -n $clipboard_file ]] && rm -f "$clipboard_file"
  rm -rf "$test_tmp"
}
trap cleanup EXIT

stubs="$test_tmp/bin"
data="$test_tmp/data"
clip_tmp="$test_tmp/clip"
mkdir -p "$stubs" "$data" "$clip_tmp"
printf 'PNGDATA' >"$data/image_png"
printf 'plain text' >"$data/text_plain"
printf '<b>html</b>' >"$data/text_html"
: >"$data/image_gif"

cat >"$stubs/wl-paste" <<'STUB'
#!/bin/bash
if [[ ${1:-} == "--list-types" ]]; then
  cat "$WL_TYPES_FILE"
elif [[ ${1:-} == "--type" ]]; then
  printf '%s\n' "$2" >>"$WL_TYPE_LOG"
  cat "$WL_DATA_DIR/${2//\//_}"
else
  exit 1
fi
STUB

cat >"$stubs/systemd-run" <<'STUB'
#!/bin/bash
printf '%s' "${@: -1}" >"$SYSTEMD_LAST_ARG"
STUB
chmod +x "$stubs/wl-paste" "$stubs/systemd-run"

run_share() {
  local status=0
  printf '%s' "$1" >"$test_tmp/types"
  : >"$test_tmp/requested"
  rm -f "$test_tmp/last"
  PATH="$stubs:$PATH" TMPDIR="$clip_tmp" WL_TYPES_FILE="$test_tmp/types" \
    WL_DATA_DIR="$data" WL_TYPE_LOG="$test_tmp/requested" \
    SYSTEMD_LAST_ARG="$test_tmp/last" \
    "$ROOT/bin/omarchy-menu-share" clipboard || status=$?
  clipboard_file=""
  [[ ! -e $test_tmp/last ]] || clipboard_file=$(cat "$test_tmp/last")
  return "$status"
}

run_share $'image/png\n'
[[ $clipboard_file == *.png ]] || fail "image clipboard uses a .png temp file" "$clipboard_file"
[[ $(cat "$clipboard_file") == "PNGDATA" ]] || fail "image clipboard pastes the image bytes"
[[ $(cat "$test_tmp/requested") == "image/png" ]] || fail "image clipboard requests image/png"
rm -f "$clipboard_file"
clipboard_file=""
pass "image clipboard shares a PNG temp file"

run_share $'text/html\ntext/plain\n'
[[ $clipboard_file == *.txt ]] || fail "text clipboard uses a .txt temp file" "$clipboard_file"
[[ $(cat "$clipboard_file") == "plain text" ]] || fail "multi-type clipboard prefers plain text" "$(cat "$clipboard_file")"
[[ $(cat "$test_tmp/requested") == "text/plain" ]] || fail "multi-type clipboard requests text/plain" "$(cat "$test_tmp/requested")"
rm -f "$clipboard_file"
clipboard_file=""
pass "multi-type clipboard shares plain text"

status=0
run_share $'image/gif\n' || status=$?
(( status == 1 )) || fail "empty clipboard image paste exits 1" "$status"
[[ ! -e $test_tmp/last ]] || fail "empty clipboard image is not sent to LocalSend"
[[ -z $(ls -A "$clip_tmp") ]] || fail "empty clipboard image removes its temp file"
pass "empty clipboard image is not shared"
