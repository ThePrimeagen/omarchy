echo "Enable ahead/behind indicators in the default Starship prompt"

starship_config="$HOME/.config/starship.toml"
# config/starship.toml as shipped before ahead/behind was added to the prompt.
stock_sha="b17c9b5f096fc125e97050e359171c6011d6b3c7d7e9ac28f630e75b4d4bb9db"
source="$OMARCHY_PATH/config/starship.toml"

# Leave missing configs and dotfile-managed symlinks alone.
if [[ ! -f $starship_config || -L $starship_config ]]; then
  exit 0
fi

# Only refresh a copy still exactly as Omarchy shipped it.
if [[ $(sha256sum <"$starship_config") != "$stock_sha  -" ]]; then
  exit 0
fi

# Updates install packages before migrations. Wait until omarchy-settings
# ships the updated default so this migration does not copy the old format.
if [[ ! -f $source ]] || ! grep -Fq '[$all_status$ahead_behind]' "$source"; then
  echo "Waiting for omarchy-settings to ship the updated starship.toml" >&2
  exit 75
fi

staged=$(mktemp "$starship_config.new.XXXXXX")
trap 'rm -f -- "$staged"' EXIT
install -m 0644 "$source" "$staged"
mv -fT -- "$staged" "$starship_config"
trap - EXIT
