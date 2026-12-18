#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

# omarchy-drive-info against lsblk layouts whose bulk PKNAME rows are not in
# tree order, so resolving the parent disk must not depend on row order.

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT
fake_bin="$test_tmp/bin"
mkdir -p "$fake_bin"

cat >"$fake_bin/lsblk" <<'STUB'
#!/bin/bash
dev="${@: -1}"
name="${dev##*/}"

case "$*" in
  "-dno PKNAME "*)
    case "$TEST_LAYOUT:$name" in
      reported:sda) ;;
      reported:sda1|reported:sda2) echo sda ;;
      util2424:nvme0n1) ;;
      util2424:nvme0n1p1|util2424:nvme0n1p2) echo nvme0n1 ;;
      *) exit 1 ;;
    esac
    ;;
  "-no PKNAME "*)
    case "$TEST_LAYOUT:$dev" in
      reported:/dev/sda) printf '\nsda\nsda\nsda2\n' ;;
      reported:/dev/sda1) echo sda ;;
      reported:/dev/sda2) printf 'sda\nsda2\n' ;;
      util2424:/dev/nvme0n1) printf 'nvme0n1p2\n\nnvme0n1\nnvme0n1\n' ;;
      util2424:/dev/nvme0n1p1) echo nvme0n1 ;;
      util2424:/dev/nvme0n1p2) printf 'nvme0n1p2\nnvme0n1\n' ;;
      *) exit 1 ;;
    esac
    ;;
  "-dno SIZE "*)
    case "$name" in
      sda) echo 931.5G ;;
      sda2) echo 929.5G ;;
      nvme0n1) echo 1.8T ;;
      nvme0n1p2) echo 950.9G ;;
      *) exit 1 ;;
    esac
    ;;
  "-dno VENDOR "*)
    case "$name" in
      sda) echo "ATA     " ;;
      nvme0n1) echo "Samsung " ;;
      sda1|sda2|nvme0n1p1|nvme0n1p2) ;;
      *) exit 1 ;;
    esac
    ;;
  "-dno MODEL "*)
    case "$name" in
      sda) echo "Samsung SSD 870 EVO 1TB" ;;
      nvme0n1) echo "SSD 990 PRO 2TB" ;;
      sda1|sda2|nvme0n1p1|nvme0n1p2) ;;
      *) exit 1 ;;
    esac
    ;;
  "-nro TYPE,NAME,FSTYPE,MOUNTPOINT "*)
    case "$name" in
      sda)
        printf 'part sda1 vfat /boot\npart sda2 crypto_LUKS \ncrypt root btrfs /\n'
        ;;
      nvme0n1)
        printf 'part nvme0n1p1 vfat /boot\npart nvme0n1p2 crypto_LUKS \ncrypt root btrfs /\n'
        ;;
      *) exit 1 ;;
    esac
    ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$fake_bin/lsblk"

assert_info() {
  local layout="$1"
  local drive="$2"
  local expected="$3"
  local description="$4"
  local output

  output=$(TEST_LAYOUT="$layout" PATH="$fake_bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-drive-info" "$drive") ||
    fail "$description (command failed)"
  [[ $output == "$expected" ]] ||
    fail "$description" "expected: $expected"$'\n'"actual:   $output"
  pass "$description"
}

assert_info reported /dev/sda \
  "/dev/sda (931.5G) - ATA Samsung SSD 870 EVO 1TB [vfat(/boot), crypto_LUKS]" \
  "reported deep PKNAME rows keep the disk model and boot partition"
assert_info reported /dev/sda2 \
  "/dev/sda2 (929.5G) - ATA Samsung SSD 870 EVO 1TB [vfat(/boot), crypto_LUKS]" \
  "reported deep PKNAME rows resolve an encrypted partition to its disk"
assert_info util2424 /dev/nvme0n1 \
  "/dev/nvme0n1 (1.8T) - Samsung SSD 990 PRO 2TB [vfat(/boot), crypto_LUKS]" \
  "util-linux 2.42.4 out-of-order rows keep the disk model and boot partition"
assert_info util2424 /dev/nvme0n1p2 \
  "/dev/nvme0n1p2 (950.9G) - Samsung SSD 990 PRO 2TB [vfat(/boot), crypto_LUKS]" \
  "util-linux 2.42.4 out-of-order rows resolve an encrypted partition to its disk"
