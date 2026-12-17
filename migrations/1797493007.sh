echo "Fix saved menu overrides that still call the retired omarchy-system-shutdown"

menu="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
[[ -f $menu ]] || exit 0
grep -qF 'omarchy-system-shutdown' "$menu" || exit 0
sed -i --follow-symlinks -E 's/(^|[^[:alnum:]_-])omarchy-system-shutdown([^[:alnum:]_-]|$)/\1omarchy-system shutdown\2/g' "$menu"
