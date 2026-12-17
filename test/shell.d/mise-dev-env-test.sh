#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
test_home="$test_tmp/home"
mise_log="$test_tmp/mise"
pkg_log="$test_tmp/pkg-add"
mkdir -p "$mock_bin" "$test_home/.local/bin" "$test_home/.cargo/bin"

cat >"$mock_bin/mise" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$OMARCHY_TEST_MISE_LOG"
SH
chmod +x "$mock_bin/mise"

cat >"$mock_bin/omarchy-pkg-add" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$OMARCHY_TEST_PKG_LOG"
SH
chmod +x "$mock_bin/omarchy-pkg-add"

export HOME="$test_home"
export OMARCHY_TEST_MISE_LOG="$mise_log"
export OMARCHY_TEST_PKG_LOG="$pkg_log"
export PATH="$mock_bin:$ROOT/bin:$PATH"

touch "$test_home/.local/bin/uv" "$test_home/.local/bin/uvx" "$test_home/.cargo/bin/uv"
: >"$mise_log"
bash "$ROOT/bin/omarchy-remove-dev-env" python >/dev/null
grep -Fx 'uninstall python --all' "$mise_log" >/dev/null || fail "Python removal uninstalls mise Python"
grep -Fx 'rm -g python' "$mise_log" >/dev/null || fail "Python removal removes the global Python declaration"
grep -q 'uv' "$mise_log" && fail "Python removal does not remove the independent uv tool"
[[ -e $test_home/.local/bin/uv && -e $test_home/.local/bin/uvx && -e $test_home/.cargo/bin/uv ]] ||
  fail "Python removal preserves uv commands"
pass "Python removal preserves the default uv tool"

mkdir -p "$test_home/.local/share/mise/installs/python" "$test_home/.config/mise"
printf 'python = "latest"\n' >"$test_home/.config/mise/config.toml"
: >"$mise_log"
: >"$pkg_log"
bash "$ROOT/bin/omarchy-install-dev-env" python >/dev/null
grep -Fx 'python' "$pkg_log" >/dev/null || fail "Python install ensures the system package"
grep -q '^use ' "$mise_log" && fail "Python install does not install a global mise Python"
grep -Fx 'uninstall python --all' "$mise_log" >/dev/null || fail "Python install uninstalls an existing mise Python"
grep -Fx 'rm -g python' "$mise_log" >/dev/null || fail "Python install removes the legacy global Python declaration"
pass "Python install keeps system Python and cleans up a legacy mise Python"

rm -rf "$test_home/.local/share/mise" "$test_home/.config/mise"
: >"$mise_log"
: >"$pkg_log"
bash "$ROOT/bin/omarchy-install-dev-env" python >/dev/null
grep -Fx 'python' "$pkg_log" >/dev/null || fail "fresh Python install ensures the system package"
[[ ! -s $mise_log ]] || fail "fresh Python install leaves mise untouched" "$(cat "$mise_log")"
pass "fresh Python install leaves mise untouched"
