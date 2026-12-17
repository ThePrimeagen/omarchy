#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
stub_bin="$test_dir/bin"
mkdir -p "$stub_bin"

# INSTALLED holds the installed package names; everything else the installer
# calls is recorded or skipped rather than touching the system.
cat >"$stub_bin/pacman" <<'STUB'
#!/bin/bash
[[ $1 == "-Q" ]] || exit 99
shift
[[ ${1:-} == "--" ]] && shift
[[ " ${INSTALLED:-} " == *" ${1:-} "* ]]
STUB
cat >"$stub_bin/omarchy-pkg-add" <<'STUB'
#!/bin/bash
printf '%s\n' "$*" >"${PKG_ARGS:?}"
STUB
printf '#!/bin/bash\nexit 0\n' >"$stub_bin/omarchy-install-gaming-gpu-lib32"
printf '#!/bin/bash\nexit 0\n' >"$stub_bin/sudo"
printf '#!/bin/bash\nexit 0\n' >"$stub_bin/setsid"
chmod +x "$stub_bin"/*

run_installer() {
  INSTALLED="$1" PKG_ARGS="$test_dir/pkg-args" \
    PATH="$stub_bin:$ROOT/bin:$PATH" \
    "$ROOT/bin/omarchy-install-gaming-lutris" >/dev/null
}

pkg_args() {
  cat "$test_dir/pkg-args"
}

run_installer wine
args=" $(pkg_args) "
[[ $args == *" wine "* && $args != *" wine-staging "* ]] ||
  fail "installing Lutris with wine keeps wine instead of requesting wine-staging" "$(pkg_args)"
pass "an installed wine is kept when installing Lutris"

run_installer ""
args=" $(pkg_args) "
[[ $args == *" wine-staging "* && $args != *" wine "* ]] ||
  fail "installing Lutris without Wine requests wine-staging" "$(pkg_args)"
pass "wine-staging is installed when no Wine is present"
