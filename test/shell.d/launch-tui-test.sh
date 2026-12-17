#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

# A window opened by an agent's command doesn't inherit the agent's colorless,
# pagerless environment, and one opened by the user keeps what they set.

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

# The terminal launcher stands in for the rest of the launch chain and records
# the environment and arguments omarchy-launch-tui hands off.
mkdir -p "$test_tmp/bin" "$test_tmp/omarchy/bin"
cat >"$test_tmp/omarchy/bin/omarchy-launch-terminal" <<STUB
#!/bin/bash
printf 'NO_COLOR=%s PAGER=%s GIT_PAGER=%s\n' "\${NO_COLOR-unset}" "\${PAGER-unset}" "\${GIT_PAGER-unset}" >"$test_tmp/window-env"
printf '%s\0' "\$@" >"$test_tmp/window-argv"
STUB
chmod +x "$test_tmp/omarchy/bin/omarchy-launch-terminal"

launch() {
  rm -f "$test_tmp/window-env" "$test_tmp/window-argv"
  env -u NO_COLOR -u PAGER -u GIT_PAGER "$@" \
    OMARCHY_PATH="$test_tmp/omarchy" \
    bash "$ROOT/bin/omarchy-launch-tui" --app-id=org.omarchy.test btop --utf-force
  cat "$test_tmp/window-env"
}

[[ $(launch NO_COLOR=1 PAGER=cat GIT_PAGER=cat) == "NO_COLOR=unset PAGER=unset GIT_PAGER=unset" ]] ||
  fail "a window opened from an agent's command gets its colors and pager back" "$(cat "$test_tmp/window-env")"
mapfile -d '' -t window_args <"$test_tmp/window-argv"
cat >"$test_tmp/bin/btop" <<'STUB'
#!/bin/bash
printf '|%s' "$@"
STUB
chmod +x "$test_tmp/bin/btop"
[[ $(PATH="$test_tmp/bin:$PATH" "${window_args[@]:3}") == $'\033]2;btop\007|--utf-force' ]] ||
  fail "omarchy-launch-tui sets OSC 2 title from the program name and preserves arguments"
pass "a window opened from an agent's command gets its colors and pager back"

# env-wrapped launches (such as agent account pins) still title after the real binary.
rm -f "$test_tmp/window-argv"
OMARCHY_PATH="$test_tmp/omarchy" \
  bash "$ROOT/bin/omarchy-launch-tui" --app-id=org.omarchy.agent env -u UNSET_ME TEST_PIN=ok btop --utf-force
mapfile -d '' -t window_args <"$test_tmp/window-argv"
[[ $(PATH="$test_tmp/bin:$PATH" "${window_args[@]:3}") == $'\033]2;btop\007|--utf-force' ]] ||
  fail "omarchy-launch-tui skips env wrappers when deriving the title"
pass "omarchy-launch-tui sets OSC 2 titles for direct and env-wrapped commands"

# --title names the window in place of the program, in either order with --app-id.
for flags in "--app-id=org.omarchy.agent|--title=My Agent" "--title=My Agent|--app-id=org.omarchy.agent"; do
  IFS='|' read -r first second <<<"$flags"
  rm -f "$test_tmp/window-argv"
  OMARCHY_PATH="$test_tmp/omarchy" bash "$ROOT/bin/omarchy-launch-tui" "$first" "$second" btop --utf-force
  mapfile -d '' -t window_args <"$test_tmp/window-argv"
  [[ ${window_args[*]:0:3} == *"--app-id=org.omarchy.agent"* ]] ||
    fail "omarchy-launch-tui keeps the app-id alongside --title ($flags)" "${window_args[*]}"
  [[ $(PATH="$test_tmp/bin:$PATH" "${window_args[@]:3}") == $'\033]2;My Agent\007|--utf-force' ]] ||
    fail "omarchy-launch-tui titles the window from --title ($flags)"
done
pass "omarchy-launch-tui takes an explicit --title"

[[ $(launch NO_COLOR=1 PAGER=less) == "NO_COLOR=1 PAGER=less GIT_PAGER=unset" ]] ||
  fail "NO_COLOR the user set for themselves stays" "$(cat "$test_tmp/window-env")"
[[ $(launch PAGER=cat GIT_PAGER=delta) == "NO_COLOR=unset PAGER=cat GIT_PAGER=delta" ]] ||
  fail "a pager the user chose stays" "$(cat "$test_tmp/window-env")"
[[ $(launch) == "NO_COLOR=unset PAGER=unset GIT_PAGER=unset" ]] ||
  fail "a plain launch is unchanged" "$(cat "$test_tmp/window-env")"
pass "what the user set for themselves stays as it is"

# launch-or-focus and its TUI/webapp wrappers must pass arguments without eval
# splitting or shell-executing metacharacters such as & and $(...).
cat >"$test_tmp/bin/hyprctl" <<'STUB'
#!/bin/bash
printf '[]\n'
STUB
cat >"$test_tmp/bin/omarchy-launch-webapp" <<STUB
#!/bin/bash
printf '%s\0' "\$@" >"$test_tmp/webapp-argv"
STUB
cat >"$test_tmp/bin/omarchy-launch-tui" <<STUB
#!/bin/bash
printf '%s\0' "\$@" >"$test_tmp/tui-argv"
STUB
chmod +x "$test_tmp/bin/hyprctl" "$test_tmp/bin/omarchy-launch-webapp" "$test_tmp/bin/omarchy-launch-tui"

marker="$test_tmp/injected"
PATH="$test_tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-launch-or-focus-webapp" "https://example.com/?a=1&b=\$(touch '$marker')"
[[ ! -e $marker ]] || fail "launch-or-focus-webapp does not execute shell metacharacters in URLs"
mapfile -d '' -t webapp_args <"$test_tmp/webapp-argv"
[[ ${#webapp_args[@]} == 1 && ${webapp_args[0]} == "https://example.com/?a=1&b=\$(touch '$marker')" ]] ||
  fail "launch-or-focus-webapp preserves URLs with & and \$()" "${webapp_args[*]}"
pass "launch-or-focus-webapp preserves URL metacharacters without eval"

PATH="$test_tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-launch-or-focus-tui" nvim "my file; touch $marker"
[[ ! -e $marker ]] || fail "launch-or-focus-tui does not execute shell metacharacters in arguments"
mapfile -d '' -t tui_args <"$test_tmp/tui-argv"
[[ ${#tui_args[@]} == 2 && ${tui_args[0]} == "nvim" && ${tui_args[1]} == "my file; touch $marker" ]] ||
  fail "launch-or-focus-tui preserves spaces and metacharacters" "${tui_args[*]}"

# Legacy single-string command invocations (such as the menu extension example)
# still work via the legacy eval path while multi-arg calls bypass eval.
PATH="$test_tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-launch-or-focus-tui" "zsh -c 'fastfetch; read -k 1'"
mapfile -d '' -t tui_args <"$test_tmp/tui-argv"
[[ ${#tui_args[@]} == 3 && ${tui_args[0]} == "zsh" && ${tui_args[1]} == "-c" && ${tui_args[2]} == "fastfetch; read -k 1" ]] ||
  fail "launch-or-focus-tui preserves legacy single-string commands" "${tui_args[*]}"
pass "launch-or-focus-tui preserves multi-arg spaces without eval and keeps legacy single-string commands"

cat >"$test_tmp/bin/omarchy-launch-app" <<STUB
#!/bin/bash
printf '%s\0' "\$@" >"$test_tmp/launch-app-argv"
STUB
chmod +x "$test_tmp/bin/omarchy-launch-app"

PATH="$test_tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-launch-or-focus" "app;touch $marker"
[[ ! -e $marker ]] || fail "single-arg launch-or-focus does not eval the window pattern"
mapfile -d '' -t app_args <"$test_tmp/launch-app-argv"
[[ ${#app_args[@]} == 2 && ${app_args[0]} == "--" && ${app_args[1]} == "app;touch $marker" ]] ||
  fail "single-arg launch-or-focus passes the pattern as one argument" "${app_args[*]}"
pass "single-arg launch-or-focus avoids eval"

cat >"$test_tmp/bin/hyprctl" <<STUB
#!/bin/bash
case \$1 in
clients) printf '[{"address":"0x1","class":"foot","title":"Diagnosing Spotify issue"},{"address":"0x2","class":"chrome-photos.google.com__-Default","title":"Photos"},{"address":"0x3","class":"foot","title":"Bind cmd+ctrl+x to Signal"},{"address":"0x4","class":"chrome-example.com__a+b(c)-Default","title":"Example"}]\n' ;;
dispatch) printf '%s\0' "\$@" >"$test_tmp/focus-argv" ;;
esac
STUB
chmod +x "$test_tmp/bin/hyprctl"
cat >"$test_tmp/bin/omarchy-launch-floating-terminal-with-presentation" <<STUB
#!/bin/bash
printf '%s\0' "\$@" >"$test_tmp/signal-install-argv"
STUB
chmod +x "$test_tmp/bin/omarchy-launch-floating-terminal-with-presentation"

rm -f "$test_tmp/focus-argv" "$test_tmp/launch-app-argv"
PATH="$test_tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-launch-or-focus" spotify "omarchy-launch-app -- /usr/bin/spotify"
[[ ! -e $test_tmp/focus-argv ]] || fail "launch-or-focus ignores a matching window title"
mapfile -d '' -t app_args <"$test_tmp/launch-app-argv"
[[ ${app_args[*]} == "-- /usr/bin/spotify" ]] || fail "launch-or-focus launches when only a title matches" "${app_args[*]}"
pass "launch-or-focus matches the window class, not its title"

rm -f "$test_tmp/focus-argv" "$test_tmp/webapp-argv"
PATH="$test_tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-launch-or-focus-webapp" "https://photos.google.com/"
[[ ! -e $test_tmp/webapp-argv ]] || fail "webapp launcher focuses an existing web app"
mapfile -d '' -t focus_args <"$test_tmp/focus-argv"
[[ ${focus_args[1]:-} == *address:0x2* ]] || fail "webapp launcher focuses the Chromium window class derived from the URL" "${focus_args[*]}"
pass "webapp launcher derives the window class from its URL"
rm -f "$test_tmp/focus-argv" "$test_tmp/webapp-argv"
PATH="$test_tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-launch-or-focus-webapp" "https://example.com/a+b(c)"
[[ ! -e $test_tmp/webapp-argv ]] || fail "webapp launcher focuses a metacharacter URL window"
mapfile -d '' -t focus_args <"$test_tmp/focus-argv"
[[ ${focus_args[1]:-} == *address:0x4* ]] || fail "webapp launcher escapes regex metacharacters in derived classes" "${focus_args[*]}"
pass "webapp launcher escapes regex metacharacters in derived classes"
printf '#!/bin/bash\nexit 1\n' | install -Dm755 /dev/stdin "$test_tmp/failbin/omarchy-webapp-window-class"
rm -f "$test_tmp/focus-argv" "$test_tmp/webapp-argv"
if PATH="$test_tmp/failbin:$test_tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-launch-or-focus-webapp" "https://photos.google.com/" 2>/dev/null; then
  fail "webapp launcher rejects a failed window class lookup"
fi
[[ ! -e $test_tmp/focus-argv && ! -e $test_tmp/webapp-argv ]] || fail "webapp launcher does not focus or launch when the window class lookup fails"
pass "webapp launcher rejects a failed window class lookup"

rm -f "$test_tmp/focus-argv" "$test_tmp/launch-app-argv" "$test_tmp/signal-install-argv"
PATH="$test_tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-launch-signal"
[[ ! -e $test_tmp/focus-argv ]] || fail "launch-signal ignores a matching window title"
if [[ -x /usr/bin/signal-desktop ]]; then
  mapfile -d '' -t app_args <"$test_tmp/launch-app-argv"
  [[ ${app_args[*]} == "-- /usr/bin/signal-desktop" ]] || fail "launch-signal launches Signal" "${app_args[*]}"
else
  mapfile -d '' -t install_args <"$test_tmp/signal-install-argv"
  [[ ${install_args[*]} == "omarchy-install-service-signal" ]] || fail "launch-signal starts the installer" "${install_args[*]}"
fi
pass "launch-signal matches the window class, not its title"

rm -f "$test_tmp/focus-argv" "$test_tmp/launch-app-argv" "$test_tmp/webapp-argv"
PATH="$test_tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-launch-spotify"
[[ ! -e $test_tmp/focus-argv ]] || fail "launch-spotify ignores a matching window title"
if [[ -x /usr/bin/spotify ]]; then
  mapfile -d '' -t app_args <"$test_tmp/launch-app-argv"
  [[ ${app_args[*]} == "-- /usr/bin/spotify" ]] || fail "launch-spotify launches the native client" "${app_args[*]}"
else
  mapfile -d '' -t webapp_args <"$test_tmp/webapp-argv"
  [[ ${#webapp_args[@]} == 1 && ${webapp_args[0]} == "https://open.spotify.com/" ]] || fail "launch-spotify launches the web app" "${webapp_args[*]}"
fi
pass "launch-spotify ignores a matching window title and launches Spotify"
