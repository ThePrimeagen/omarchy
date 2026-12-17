echo "Enable docker.service for existing Docker DB containers"

if systemctl is-enabled --quiet docker.service 2>/dev/null; then
  exit 0
fi

omarchy-cmd-present docker || exit 0

containers=$(sudo docker ps -a --format '{{.Names}}' 2>/dev/null || true)
if grep -qE '^(mysql8|postgres18|mariadb11|redis|mongodb|mssql)$' <<<"$containers"; then
  sudo systemctl enable --now docker.service
fi
