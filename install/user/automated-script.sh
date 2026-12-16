# The installer abort screen prints ./automated_script.sh as the way to retry
# an aborted installation, so that command has to exist in the home directory.
if [[ ! -e $HOME/automated_script.sh ]]; then
  cat > "$HOME/automated_script.sh" <<'EOF'
#!/bin/bash

# Retry an aborted Omarchy installation.
if command -v omarchy-installer >/dev/null; then
  omarchy-installer "$@"
elif command -v omarchy-iso-install >/dev/null; then
  omarchy-iso-install "$@"
else
  echo "The Omarchy installer is not installed on this system."
  echo "Boot the Omarchy ISO and run the installer again to retry."
fi
EOF
  chmod +x "$HOME/automated_script.sh"
fi
