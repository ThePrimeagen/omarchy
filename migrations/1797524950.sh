echo "Fix the single-dash disable-gpu flag in Obsidian user flags"

flags="${XDG_CONFIG_HOME:-$HOME/.config}/obsidian/user-flags.conf"
[[ -f $flags ]] || exit 0
grep -qx -- "-disable-gpu" "$flags" || exit 0
sed --follow-symlinks -i 's/^-disable-gpu$/--disable-gpu/' "$flags"
