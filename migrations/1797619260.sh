echo "Move the XDG desktop directory out of the home folder"

user_dirs="${XDG_CONFIG_HOME:-$HOME/.config}/user-dirs.dirs"
[[ -f $user_dirs ]] || exit 0

desktop=$(sed -n 's/^XDG_DESKTOP_DIR="\(.*\)"$/\1/p' "$user_dirs" | tail -n1)
[[ $desktop == '$HOME' || $desktop == '$HOME/' ]] || exit 0

mkdir -p "$HOME/.local/share/desktop"
xdg-user-dirs-update --set DESKTOP "$HOME/.local/share/desktop"
rmdir "$HOME/Desktop" 2>/dev/null || true
