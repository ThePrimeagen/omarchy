echo "Repair Bambu Studio package directory permissions"

bambu_dir=/opt/bambustudio-bin

[[ -d $bambu_dir ]] || exit 0
if [[ -n $(find "$bambu_dir" -type d ! -perm -o+rx -print -quit) ]]; then
  sudo chmod -R u=rwX,go=rX "$bambu_dir"
fi
