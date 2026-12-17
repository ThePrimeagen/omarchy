echo "Apply Omarchy's browser policies where Zen reads them"

omarchy-pkg-present zen-browser-bin || exit 0

source "$OMARCHY_PATH/install/helpers/browser-policy.sh"
browser_policy_setup_firefox_distribution /opt/zen-browser-bin/distribution
