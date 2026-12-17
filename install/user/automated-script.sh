# The installer prints "./automated_script.sh" as the way to retry an
# aborted installation, so that command must exist where the shell prompt
# starts: the user's home directory. On the live ISO it restarts the
# installer; on an installed system there is nothing left to install.
tee ~/automated_script.sh >/dev/null <<'EOF'
#!/bin/bash

if command -v omarchy-installer >/dev/null 2>&1; then
  exec omarchy-installer "$@"
fi

echo "Omarchy is already installed; there is no installation to retry."
EOF
chmod +x ~/automated_script.sh
