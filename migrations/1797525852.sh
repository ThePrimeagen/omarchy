echo "Remove the rejected BrowserColorScheme policy from Chromium-family browsers"

source "$OMARCHY_PATH/install/helpers/browser-policy.sh"

stale=0
for dir in "${BROWSER_POLICY_MANAGED_DIRS[@]}"; do
  [[ -f $dir/color.json ]] || continue
  grep -q '"BrowserColorScheme"' "$dir/color.json" || continue
  stale=1
  break
done
(( stale )) || exit 0

omarchy-theme-set-browser
