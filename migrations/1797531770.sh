echo "Remove the global mise Python that shadowed the system Python"

# omarchy-install-dev-env python used to run `mise use --global python@latest`.
# A global mise Python puts its shims ahead of /usr/bin/python3 and breaks
# system tools that import distro packages such as gi.
mise_data=${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}
mise_config=${MISE_GLOBAL_CONFIG_FILE:-${MISE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/mise}/config.toml}
if [[ -d $mise_data/installs/python || -e $mise_data/shims/python3 || -L $mise_data/shims/python3 ]] ||
  { [[ -f $mise_config ]] && grep -qE '^[[:space:]]*python[[:space:]]*=' "$mise_config"; }; then
  omarchy-remove-dev-env python
fi
