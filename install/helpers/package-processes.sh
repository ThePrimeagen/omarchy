package_processes() {
  local package=$1 path exe pid
  local -A owned=()
  while IFS= read -r path; do owned[$path]=1; done < <(pacman -Qlq "$package" 2>/dev/null)
  ((${#owned[@]})) || return
  for pid in /proc/[0-9]*; do
    exe=$(readlink "$pid/exe" 2>/dev/null) || continue
    exe=${exe%" (deleted)"}
    [[ -n ${owned[$exe]:-} ]] && echo "${pid##*/}"
  done
}
package_has_window() {
  local pids=$1 clients
  clients=$(hyprctl clients -j 2>/dev/null) || return 1
  jq -e --argjson pids "[${pids//$'\n'/,}]" 'any(.[]; .pid as $pid | $pids | index($pid))' <<<"$clients" >/dev/null 2>&1
}
