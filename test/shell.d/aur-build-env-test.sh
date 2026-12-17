#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

unset "${!MISE_@}" clean_path

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT
mock_bin="$test_tmp/bin"
log="$test_tmp/yay-env"
mkdir -p "$mock_bin"

cat >"$mock_bin/yay" <<'STUB'
#!/bin/bash
{
  printf 'path:%s\n' "$PATH"
  for name in PYTHONHOME PYTHONPATH VIRTUAL_ENV NODE_PATH NODE_OPTIONS NPM_CONFIG_PREFIX GOROOT GOBIN JAVA_HOME; do
    printenv "$name" || printf '%s=\n' "$name"
  done
} >"$OMARCHY_TEST_AUR_LOG"
STUB
for stub in omarchy-pkg-missing omarchy-pkg-aur-accessible fzf; do
  printf '#!/bin/bash\nexit 0\n' >"$mock_bin/$stub"
done
cat >"$mock_bin/pacman" <<'STUB'
#!/bin/bash
[[ $* != "-Qmi" ]] || printf 'Name            : example-aur\nPackager        : Unknown Packager\nInstall Reason  : Explicitly installed\nValidated By    : None\n'
STUB
chmod +x "$mock_bin/yay" "$mock_bin/omarchy-pkg-missing" "$mock_bin/omarchy-pkg-aur-accessible" "$mock_bin/fzf" "$mock_bin/pacman"

expected=$'path:'"$mock_bin:$ROOT/bin:/usr/bin:/bin"
for name in PYTHONHOME PYTHONPATH VIRTUAL_ENV NODE_PATH NODE_OPTIONS NPM_CONFIG_PREFIX GOROOT GOBIN JAVA_HOME; do
  expected+=$'\n'"$name="
done

check_script() {
  local script=$1
  shift
  : >"$log"
  env PATH="$mock_bin:$ROOT/bin:$test_tmp/mise/shims:$test_tmp/custom/shims:$test_tmp/custom/data/installs/python/bin:/usr/bin:/bin" \
    MISE_SHIMS_DIR="$test_tmp/custom/shims" MISE_DATA_DIR="$test_tmp/custom/data" clean_path=/caller-controlled \
    PYTHONHOME=/mise/python-home PYTHONPATH=/mise/python VIRTUAL_ENV=/mise/venv NODE_PATH=/mise/node \
    NODE_OPTIONS=--trace NPM_CONFIG_PREFIX=/mise/npm GOROOT=/mise/go GOBIN=/mise/gobin JAVA_HOME=/mise/java \
    OMARCHY_TEST_AUR_LOG="$log" "$ROOT/bin/$script" "$@" >/dev/null 2>&1
  [[ $(<"$log") == "$expected" ]] || fail "$script strips mise and developer variables before yay" "$(<"$log")"
  pass "$script strips mise and developer variables before yay"
}

check_script omarchy-pkg-aur-add some-aur-pkg
check_script omarchy-pkg-aur-install
check_script omarchy-update-aur-pkgs

for path_value in "" "$test_tmp/mise/shims"; do
  fallback=$(PATH="$path_value" HOME="$test_tmp" "$BASH" -c 'set -euo pipefail; source "$1"; printf "%s" "$PATH"' bash "$ROOT/bin/omarchy-aur-env")
  [[ $fallback == "/usr/local/bin:/usr/bin:/bin" ]] || fail "aur env falls back to system PATH for empty or all-mise PATH" "$fallback"
done
pass "aur env handles empty and all-mise PATH under set -u"
