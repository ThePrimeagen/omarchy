#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
test_home="$test_tmp/home"
mise_log="$test_tmp/mise"
mkdir -p "$mock_bin" "$test_home/.local/bin" "$test_home/.cargo/bin"

cat >"$mock_bin/mise" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$OMARCHY_TEST_MISE_LOG"
SH
chmod +x "$mock_bin/mise"

export HOME="$test_home"
export OMARCHY_TEST_MISE_LOG="$mise_log"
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

cargo_home="$test_tmp/cargo"
rustup_log="$test_tmp/rustup"
mkdir -p "$cargo_home/bin"
cat >"$cargo_home/bin/rustup" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$OMARCHY_TEST_RUSTUP_LOG"
SH
chmod +x "$cargo_home/bin/rustup"

export CARGO_HOME="$cargo_home"
export OMARCHY_TEST_RUSTUP_LOG="$rustup_log"
: >"$mise_log"
bash "$ROOT/bin/omarchy-remove-dev-env" rust >/dev/null
grep -Fx 'self uninstall -y' "$rustup_log" >/dev/null || fail "Rust removal uninstalls legacy rustup from CARGO_HOME"
grep -Fx 'uninstall rust --all' "$mise_log" >/dev/null || fail "Rust removal uninstalls mise Rust"
grep -Fx 'rm -g rust' "$mise_log" >/dev/null || fail "Rust removal removes the global Rust declaration"
pass "Rust removal uses CARGO_HOME and mise"
