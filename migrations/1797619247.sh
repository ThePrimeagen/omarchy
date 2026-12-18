echo "Stop pinning Python globally through Mise"

omarchy-cmd-present mise || exit 0

# A global Python pin puts Mise's Python ahead of /usr/bin, where apps with an
# embedded Python (Blender) pick it up and crash. Keep installed versions.
if [[ -n $(mise ls -g python 2>/dev/null) ]]; then
  mise rm -g --no-prune python
fi
