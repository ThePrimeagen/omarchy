echo "Point the China web app launchers at their namespaced icons"

applications=${XDG_DATA_HOME:-$HOME/.local/share}/applications

for app in Bilibili Weibo Amap; do
  desktop_file=$applications/$app.desktop
  [[ -f $desktop_file ]] || continue
  icon=${app,,}
  sed --follow-symlinks -i "s/^Icon=$icon\$/Icon=omarchy-$icon/" "$desktop_file"
done
