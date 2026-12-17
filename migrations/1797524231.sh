echo "Install asusctl on ASUS TUF laptops so their keyboard lighting follows the theme"

if ! omarchy-hw-asus-tuf; then
  exit 0
fi

omarchy-pkg-add asusctl
omarchy-theme-set-keyboard-asus-rog || true
