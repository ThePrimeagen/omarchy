#!/bin/bash

set -euo pipefail

source "$(dirname "$0")/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT
bin="$test_tmp/bin"
mkdir -p "$bin"
cat >"$bin/ufw" <<'SH'
#!/bin/bash
printf '%s %s\n' "${0##*/}" "$*" >>"$TEST_LOG"
SH
ln -s ufw "$bin/ufw-docker"
chmod +x "$bin/ufw"

run_firewall() {
  rm -f "$test_tmp/stamp" "$test_tmp/calls"
  printf 'IPV6=%s\n' "$1" >"$test_tmp/ufw"
  TEST_LOG="$test_tmp/calls" PATH="$bin:$PATH" OMARCHY_PATH="$ROOT" \
    OMARCHY_FIREWALL_RULES_ONLY=1 OMARCHY_FIREWALL_STAMP="$test_tmp/stamp" \
    OMARCHY_UFW_CONF="$test_tmp/ufw" OMARCHY_IPV6_SYSCTL=/proc/sys/net/ipv6 \
    bash -euo pipefail "$ROOT/install/config/firewall.sh"
}

run_firewall yes
! grep -Eqx 'ufw allow 53317/(udp|tcp)' "$test_tmp/calls" || fail "firewall does not open LocalSend to any source"
grep -Eqx 'ufw --force delete allow 53317/(udp|tcp)' "$test_tmp/calls" || fail "old Anywhere LocalSend rules are removed"
for net in 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 fc00::/7 fe80::/10; do
  for proto in udp tcp; do
    grep -Fxq "ufw allow from $net to any port 53317 proto $proto" "$test_tmp/calls" ||
      fail "LocalSend $proto is scoped to $net"
  done
done
[[ $(<"$test_tmp/stamp") == 2 ]] || fail "firewall rules version is bumped"
pass "LocalSend firewall rules are scoped to private networks"

run_firewall no
! grep -Eq 'fc00::/7|fe80::/10' "$test_tmp/calls" || fail "IPv6 LocalSend rules stay off when IPv6 is disabled"
pass "IPv6 LocalSend rules stay off when IPv6 is disabled"
