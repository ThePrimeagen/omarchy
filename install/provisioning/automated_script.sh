#!/bin/bash

set -euo pipefail

export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"

source "$OMARCHY_PATH/install/provisioning/setup-form.sh"

notice() {
  echo "$1"
  sleep "${2:-2}"
}

while true; do
  echo "$(omarchy_form_text setupForm.machineIntro)"
  echo
  if omarchy_prompt_language; then
    break
  fi
done
