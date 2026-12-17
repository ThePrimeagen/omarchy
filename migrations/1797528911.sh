echo "Use output-relative slurp coordinates for screenshare region selection"

picker_config="$HOME/.config/hyprland-preview-share-picker/config.yaml"
old="  command: slurp -f '%o@%x,%y,%w,%h'"
new="  command: slurp -f '%o@%X,%Y,%W,%H'"

[[ -f $picker_config ]] || exit 0
grep -Fqx -- "$old" "$picker_config" || exit 0

tmp=$(mktemp)
awk -v old="$old" -v new="$new" '$0 == old { $0 = new } { print }' "$picker_config" >"$tmp"
cat "$tmp" >"$picker_config"
rm -f "$tmp"
