#!/bin/bash

set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sed \
  -e "s|^NM_DNS_CONF=.*|NM_DNS_CONF=$tmp/networkmanager-dns.conf|" \
  -e "s|/etc/systemd/resolved.conf|$tmp/resolved.conf|g" \
  "$ROOT/bin/omarchy-dns" >"$tmp/omarchy-dns"
chmod +x "$tmp/omarchy-dns"

classify() {
  local expected="$1"
  local nm_servers="$2"
  local resolved_servers="$3"
  local description="$4"
  local actual

  rm -f "$tmp/networkmanager-dns.conf" "$tmp/resolved.conf"
  if [[ -n $nm_servers ]]; then
    printf '[global-dns]\n\n[global-dns-domain-*]\nservers=%s\n' "$nm_servers" >"$tmp/networkmanager-dns.conf"
  fi
  if [[ -n $resolved_servers ]]; then
    printf '[Resolve]\nDNS=%s\n' "$resolved_servers" >"$tmp/resolved.conf"
  fi

  actual=$("$tmp/omarchy-dns")
  [[ $actual == "$expected" ]] || fail "$description" "expected $expected, got $actual"
  pass "$description"
}

classify Custom "20.20.20.3,1.1.1.1" "" "mixed Custom list containing 1.1.1.1 reports Custom"
classify Custom "" "192.168.1.1 8.8.8.8" "mixed resolved list containing 8.8.8.8 reports Custom"
classify Custom "211.1.1.10" "" "address merely containing 1.1.1.1 reports Custom"
classify Cloudflare "1.1.1.1,1.0.0.1,2606:4700:4700::1111,2606:4700:4700::1001" "" "exact Cloudflare preset reports Cloudflare"
classify Google "" "8.8.8.8#dns.google 8.8.4.4#dns.google 2001:4860:4860::8888#dns.google 2001:4860:4860::8844#dns.google" "exact Google preset with TLS hostnames reports Google"
classify AliDNS "223.5.5.5,223.6.6.6,2400:3200::1,2400:3200:baba::1" "" "exact AliDNS preset reports AliDNS"
classify DHCP "" "" "no configured servers reports DHCP"
