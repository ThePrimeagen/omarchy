echo "Move Firefox and Zen preferences out of the distribution policy so an administrator policy cannot drop them"

source "$OMARCHY_PATH/install/helpers/browser-policy.sh"

for dir in "${BROWSER_POLICY_FIREFOX_DIRS[@]}"; do
  root=${dir%/*}
  [[ -d $root ]] || continue
  browser_policy_install_firefox_preferences "$root"
done
