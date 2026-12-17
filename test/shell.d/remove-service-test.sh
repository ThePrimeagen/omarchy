#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
mkdir -p "$tmp_dir/bin"
cat >"$tmp_dir/bin/stub" <<'SH'
#!/bin/bash
name=${0##*/}
echo "$name:$*" >>"$TEST_LOG"
[[ $name != omarchy-plugin-disable ]] || exit "${TEST_PLUGIN_FAIL:-0}"
[[ $name != omarchy-pkg-drop ]] || exit "${TEST_PKG_FAIL:-0}"
if [[ $name == sudo ]]; then
  [[ ${TEST_SUDO:-fail} != cancel ]] || { kill -INT "$PPID"; exit 1; }
  [[ ${TEST_SUDO:-fail} != fail ]] || exit 1
  [[ $* != "systemctl disable --now tailscaled.service" || ${TEST_SYSTEMCTL_FAIL:-0} != 1 ]] || exit 1
fi
SH
chmod +x "$tmp_dir/bin/stub"
for c in sudo tailscale systemctl omarchy-plugin-disable omarchy-webapp-remove omarchy-pkg-drop; do ln -s stub "$tmp_dir/bin/$c"; done

run_remove() {
  : >"$tmp_dir/log"
  set +e
  output=$(env PATH="$tmp_dir/bin:$PATH" TEST_LOG="$tmp_dir/log" TEST_SUDO="${TEST_SUDO:-fail}" \
    TEST_SYSTEMCTL_FAIL="${TEST_SYSTEMCTL_FAIL:-0}" TEST_PLUGIN_FAIL="${TEST_PLUGIN_FAIL:-0}" \
    bash "$ROOT/bin/$1" 2>&1)
  status=$?
  set -e
}

for script in omarchy-remove-service-tailscale omarchy-remove-service-dropbox; do
  for mode in fail cancel; do
    expected=1; [[ $mode == fail ]] || expected=130
    TEST_SUDO=$mode run_remove "$script"
    (( status == expected )) || fail "$script exits $expected when sudo $mode" "status=$status output=$output"
    [[ $(<"$tmp_dir/log") == 'sudo:true' && $output != *"has been removed"* ]] ||
      fail "$script teardown or success claim after sudo $mode" "log=$(cat "$tmp_dir/log") output=$output"
  done
done
pass "service removal aborts before teardown when sudo fails or is cancelled"
TEST_SUDO=ok TEST_SYSTEMCTL_FAIL=1 TEST_PLUGIN_FAIL=1 run_remove omarchy-remove-service-tailscale
(( status != 0 )) && grep -Fq 'omarchy-pkg-drop:tailscale' "$tmp_dir/log" && [[ $output != *"Tailscale has been removed."* ]] ||
  fail "tailscale removal reports teardown failures without aborting before package removal" "status=$status log=$(cat "$tmp_dir/log") output=$output"
TEST_SUDO=ok run_remove omarchy-remove-service-tailscale
(( status == 0 )) && [[ $output == *"Tailscale has been removed."* ]] ||
  fail "tailscale removal succeeds when teardown succeeds" "status=$status output=$output"
pass "tailscale removal completes and reports success"
