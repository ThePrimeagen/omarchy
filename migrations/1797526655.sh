echo "Restrict LocalSend firewall rules to private networks"

command -v ufw >/dev/null 2>&1 || exit 0
added_rules=$(sudo ufw show added)
grep -Eq '^ufw allow 53317/(tcp|udp)$' <<<"$added_rules" || exit 0

localnets=(10.0.0.0/8 172.16.0.0/12 192.168.0.0/16)
if [[ -f /etc/default/ufw ]] && grep -Eq '^IPV6=yes' /etc/default/ufw &&
  [[ -d /proc/sys/net/ipv6 ]]; then
  localnets+=(fc00::/7 fe80::/10)
fi

for net in "${localnets[@]}"; do
  sudo ufw allow from "$net" to any port 53317 proto udp >/dev/null
  sudo ufw allow from "$net" to any port 53317 proto tcp >/dev/null
done

sudo ufw --force delete allow 53317/udp >/dev/null 2>&1 || true
sudo ufw --force delete allow 53317/tcp >/dev/null 2>&1 || true
