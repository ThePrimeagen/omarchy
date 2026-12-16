# The ISO installer's abort screen tells the user to retry later by running
# ./automated_script.sh from their home directory, so seed that command there.
cat >"$HOME/automated_script.sh" <<'SCRIPT'
#!/bin/bash

# Retry command named by the ISO installer's abort screen. On install media
# the installer itself ships as /root/.automated_script.sh, with
# /root/configurator beside it; run it where it exists. Elsewhere, restart
# the installer form shared by the ISO configurator and first-boot owner
# setup, which asks the same questions in the same order.

export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"

notice() {
  gum style --foreground 1 "$1"
  sleep "${2:-1}"
}

installer=""
for candidate in /root/.automated_script.sh /root/configurator; do
  if [[ -x $candidate ]]; then
    installer=$candidate
    break
  fi
done

if [[ -n $installer ]]; then
  "$installer" "$@"
else
  source "$OMARCHY_PATH/install/provisioning/setup-form.sh"

  clear
  gum style --foreground 2 -- "$(<"$OMARCHY_PATH/logo.txt")"
  echo

  while true; do
    omarchy_prompt_language || continue
    omarchy_prompt_keyboard || continue
    if gum confirm --affirmative "Yes" --negative "No" "Abandon installation and return to the shell?"; then
      break
    fi
  done
fi
SCRIPT
chmod +x "$HOME/automated_script.sh"
