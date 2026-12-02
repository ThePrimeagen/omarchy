#!/bin/bash

# The retry command the aborted install screen prints, run as printed from the
# home prompt. As root with owner provisioning still pending it restarts that
# setup; anywhere else it opens the installer's first screen, the language
# picker, in the current terminal.

export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"

if (( EUID == 0 )) && [[ -f /var/lib/omarchy/provisioning/pending ]]; then
  exec omarchy-provision-owner
fi

# The setup form the installer and first-boot owner setup share.
source "$OMARCHY_PATH/install/provisioning/setup-form.sh"

LOGO_PATH="$OMARCHY_PATH/logo.txt"

while true; do
  printf '\033[H\033[2J'
  if [[ -r $LOGO_PATH ]]; then
    gum style --foreground 2 -- "$(<"$LOGO_PATH")" || cat "$LOGO_PATH"
  fi
  echo
  gum style "$(omarchy_form_text setupForm.machineIntro)" || true
  echo
  omarchy_prompt_language && status=0 || status=$?
  ((status == 0)) && break
  ((status == OMARCHY_FORM_SIGNAL)) && break
done
