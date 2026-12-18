#!/bin/bash
# omarchy:exclusive
# Its panel holds the compositor's one focus grab while open.

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

require_quickshell "keyboard panel close test"

run_qml_fixture keyboard-panel-close "KeyboardPanel closes when owner.close() throws" Ui Commons
