#!/bin/bash

# A file Omarchy writes into /usr belongs to nobody, and the
# day a package starts shipping that same path, pacman refuses the upgrade for
# everyone who has the file. omarchy-update-system-pkgs-when-conflicted recovers from
# that, but the cheaper answer is to ship the file in the package instead.
#
# This flags a script writing such a path unless a PKGBUILD installs it, or it
# is recorded below with the reason it cannot be packaged.
#
# It is a net, not a proof: it reads the destination off the command, so a path
# assembled from variables passes through. The two known cases are recorded
# below, and a new one is caught only if it names the path where it writes it.

set -euo pipefail

source "$(dirname "$0")/base-test.sh"

# The PKGBUILDs live in the omarchy-pkgs checkout, wherever this machine keeps it.
if find_omarchy_pkgs; then
  python3 - "$ROOT" "$OMARCHY_PKGS_ROOT" <<'PYTHON'
import os, re, sys
from pathlib import Path

root = Path(sys.argv[1])

# Paths Omarchy writes into /usr that no package owns, with the reason.
allowed = {
  # Hardware-conditional sleep hooks, installed only on the machines that need
  # them so the hook does not exist where it does not apply.
  "/usr/lib/systemd/system-sleep",
  # Written through a variable, so the scan below cannot see them at the point
  # they are written. These drop configuration into another project's tree
  # rather than Omarchy's and are not candidates for omarchy-settings.
  "/usr/share/chromium/extensions",
  "/usr/lib/firefox/distribution",
  # Claude's extension is registered only when the user selects Claude.
  "/usr/share/google-chrome/extensions",
  "/usr/share/microsoft-edge/extensions",
  # Static content that belongs in omarchy-settings. It cannot move there in the
  # same release that first ships omarchy-update-system-pkgs-when-conflicted: the
  # upgrade carrying the handler is the one that would hit the conflict, and the
  # handler only helps once it is on disk. Package it the release after.
  "/usr/lib/chromium/initial_preferences",
}

# One-time 3.x upgrade. It runs before this rule existed and cannot be made to
# retroactively matter for machines that already ran it.
skip_scripts = {"bin/omarchy-upgrade-to-quattro"}

pkgs_root = Path(sys.argv[2])
packaged = "\n".join(p.read_text() for p in pkgs_root.glob("*/PKGBUILD"))

# Commands that put a file somewhere, as opposed to reading one.
# /etc is administrator territory that Omarchy legitimately edits. /usr is
# package territory, where writing anything is the thing worth catching.
# The command itself, not a word inside a longer name: omarchy-hook-install
# copies a package's file out of /usr, which is reading it.
writer = re.compile(r"(?<![\w.-])(tee|cp|install|ln)(?![\w.-])|>\s*/usr/")
target = re.compile(r"/usr/[A-Za-z0-9._@/+-]+")
for code, writes in (
  ("omarchy-hook-install theme-set /usr/share/owe/10-owe-sync", False),
  ("sudo install -Dm644 10-owe-sync /usr/share/owe/10-owe-sync", True),
  ("cp -f hook /usr/lib/systemd/system-sleep/hook", True),
  ("printf x | sudo tee /usr/share/x/y", True),
):
  if bool(writer.search(code)) != writes:
    print(f"not ok - the writer pattern {'misses' if writes else 'flags'} {code!r}", file=sys.stderr)
    sys.exit(1)

problems = []
for base in ("bin", "install", "migrations"):
  for path in sorted((root / base).rglob("*")):
    if not path.is_file():
      continue
    rel = str(path.relative_to(root))
    if rel in skip_scripts:
      continue
    # Join continuations first, so a command split across lines is judged whole
    # rather than as a source path on one line and a destination on the next.
    joined, buf, start = [], "", 1
    for lineno, line in enumerate(path.read_text(errors="ignore").splitlines(), 1):
      if not buf:
        start = lineno
      if line.rstrip().endswith("\\"):
        buf += line.rstrip()[:-1] + " "
        continue
      joined.append((start, buf + line))
      buf = ""
    if buf:
      joined.append((start, buf))

    for lineno, line in joined:
      code = line.split("#", 1)[0]
      if not writer.search(code):
        continue
      # A redirection names its destination directly. Otherwise cp/install/ln
      # put the destination last, and anything earlier is a source being read.
      redirect = re.search(r">\s*\"?(/usr/[^\s\"]+)", code)
      if redirect:
        hit = redirect.group(1).rstrip("/")
      else:
        tokens = re.sub(r"[12]?>\s*\S+", "", code).split()
        if not tokens or not tokens[-1].startswith("/usr/"):
          continue
        hit = tokens[-1].rstrip("/")
      # Omarchy's own tree and its binaries are covered elsewhere.
      if hit.startswith(("/usr/share/omarchy", "/usr/bin")) or hit.count("/") < 3:
        continue
      # Directory or file form of a recorded path both count as recorded, but
      # only on a path boundary: system-sleeping is not system-sleep.
      def covers(a, b):
        return a == b or b.startswith(a + "/")
      if any(covers(a, hit) or covers(hit, a) for a in allowed):
        continue
      # Likewise in the PKGBUILD text, where the path is a destination rather
      # than a prefix of a longer one.
      if re.search(re.escape(hit) + r'(?=["\'\s]|$)', packaged, re.M):
        continue
      problems.append(f"{rel}:{lineno}: {hit}")

if problems:
  print("not ok - Omarchy writes paths under /usr that no package owns", file=sys.stderr)
  for p in problems:
    print(f"  {p}", file=sys.stderr)
  print(
    "\nShip it from a PKGBUILD so pacman owns it, or record it in this test\n"
    "with the reason it cannot be packaged.",
    file=sys.stderr,
  )
  sys.exit(1)
PYTHON
  pass "no Omarchy script writes a path under /usr that no package owns"
else
  skip "no Omarchy script writes a path under /usr that no package owns: needs the omarchy-pkgs checkout; set OMARCHY_PKGS_PATH to it"
fi

for script in bin/omarchy-hibernation-setup bin/omarchy-device-gpu-hybrid; do
  grep -F '"${destination%/*}/.${destination##*/}.omarchy.XXXXXX"' "$ROOT/$script" >/dev/null ||
    fail "$script reserves a hidden sibling for the privileged replacement"
  grep -F 'sudo /usr/bin/install -m "$mode" -o root -g root -T "$source" "$stage"' "$ROOT/$script" >/dev/null ||
    fail "$script prepares privileged files with final root ownership and mode"
  grep -F 'sudo /usr/bin/mv -Tf -- "$stage" "$destination"' "$ROOT/$script" >/dev/null ||
    fail "$script atomically replaces the privileged destination"
  if grep -F 'sudo /usr/bin/chmod "$mode" "$destination"' "$ROOT/$script" >/dev/null; then
    fail "$script changes mode after publishing the privileged destination"
  fi
done

grep -F '  /usr/lib/systemd/system-sleep/keyboard-backlight 0755' "$ROOT/bin/omarchy-hibernation-setup" >/dev/null ||
  fail "hibernation setup installs keyboard-backlight as a root-owned executable"

hook_install_line=$(rg -n '^if ! install_root_file .*keyboard-backlight' "$ROOT/bin/omarchy-hibernation-setup" | cut -d: -f1)
resume_marker_line=$(rg -n '^echo "HOOKS\+=\(resume\)"' "$ROOT/bin/omarchy-hibernation-setup" | cut -d: -f1)
[[ -n $hook_install_line && -n $resume_marker_line ]] ||
  fail "hibernation setup keeps recognizable hook-install and resume-marker steps"
(( hook_install_line < resume_marker_line )) ||
  fail "hibernation setup marks completion before a failed hook install can be retried"

grep -F '  /usr/lib/systemd/system-sleep/force-igpu 0755' "$ROOT/bin/omarchy-device-gpu-hybrid" >/dev/null ||
  fail "hybrid GPU setup installs force-igpu as a root-owned executable"
grep -F '  /etc/systemd/system/supergfxd.service.d/delay-start.conf 0644' "$ROOT/bin/omarchy-device-gpu-hybrid" >/dev/null ||
  fail "hybrid GPU setup installs its root service drop-in as root-owned configuration"

delay_install_line=$(rg -n '^    if ! install_root_file .*delay-start\.conf' "$ROOT/bin/omarchy-device-gpu-hybrid" | cut -d: -f1)
force_install_line=$(rg -n '^    if ! install_root_file .*force-igpu' "$ROOT/bin/omarchy-device-gpu-hybrid" | cut -d: -f1)
config_switch_line=$(rg -n '^    sudo sed -i \\' "$ROOT/bin/omarchy-device-gpu-hybrid" | tail -1 | cut -d: -f1)
[[ -n $delay_install_line && -n $force_install_line && -n $config_switch_line ]] ||
  fail "hybrid GPU setup keeps recognizable support-file and config-switch steps"
(( delay_install_line < config_switch_line && force_install_line < config_switch_line )) ||
  fail "hybrid GPU setup switches config before every required file is installed"

grep -Fq '/usr/bin/grep -Eq' "$ROOT/default/systemd/system-sleep/force-igpu" ||
  fail "force-igpu does not guard execution with the configured GPU mode"

if rg -n 'cp -p.*(system-sleep|supergfxd\.service\.d)' "$ROOT/bin/omarchy-hibernation-setup" "$ROOT/bin/omarchy-device-gpu-hybrid"; then
  fail "privileged sleep and hybrid GPU files are never copied with source ownership"
fi

pass "system-sleep hooks and the hybrid GPU drop-in enforce root ownership"

# force-igpu: a failed Vfio confirmation must still restore Integrated.
gpu_tmp=$(mktemp -d)
trap 'rm -rf "$gpu_tmp"' EXIT
mkdir -p "$gpu_tmp/bin" "$gpu_tmp/etc" "$gpu_tmp/run"
for tool in install grep rm; do ln -s "/usr/bin/$tool" "$gpu_tmp/bin/$tool"; done
printf '#!/bin/sh\nshift 2\nexec "$@"\n' >"$gpu_tmp/bin/timeout"
printf '#!/bin/sh\nexit 0\n' >"$gpu_tmp/bin/sleep"
cat >"$gpu_tmp/bin/supergfxctl" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >>"$LOG"
if [[ $1 == -m ]]; then
  [[ $2 == "${FAIL_CONFIRM:-}" ]] || echo "$2" >"$STATE"
  exit 0
fi
[[ $1 == -g ]] && cat "$STATE"
SH
chmod +x "$gpu_tmp/bin/timeout" "$gpu_tmp/bin/sleep" "$gpu_tmp/bin/supergfxctl"
printf 'Hybrid\n' >"$gpu_tmp/state"
: >"$gpu_tmp/run/omarchy-force-igpu-integrated"
sed -e "s|/usr/bin/|$gpu_tmp/bin/|g" \
  -e "s|/etc/supergfxd.conf|$gpu_tmp/etc/supergfxd.conf|g" \
  -e "s|/run/omarchy-force-igpu-integrated|$gpu_tmp/run/omarchy-force-igpu-integrated|g" \
  "$ROOT/default/systemd/system-sleep/force-igpu" >"$gpu_tmp/force-igpu"
PATH="$gpu_tmp/bin:$PATH" LOG="$gpu_tmp/hook.log" STATE="$gpu_tmp/state" FAIL_CONFIRM=Vfio \
  bash "$gpu_tmp/force-igpu" post hibernate >"$gpu_tmp/hook.out" 2>&1 ||
  fail "force-igpu continues to Integrated after a failed Vfio switch" "$(cat "$gpu_tmp/hook.out")"
grep -qx -- '-m Integrated' "$gpu_tmp/hook.log" ||
  fail "force-igpu requests Integrated after an unconfirmed Vfio switch"
[[ ! -e "$gpu_tmp/run/omarchy-force-igpu-integrated" ]] ||
  fail "force-igpu clears its restore marker after restoring Integrated"
pass "force-igpu restores Integrated when the Vfio transition cannot be confirmed"

printf 'Hybrid\n' >"$gpu_tmp/state"
: >"$gpu_tmp/run/omarchy-force-igpu-integrated"
PATH="$gpu_tmp/bin:$PATH" LOG="$gpu_tmp/hook2.log" STATE="$gpu_tmp/state" FAIL_CONFIRM=Integrated \
  bash "$gpu_tmp/force-igpu" post hibernate >"$gpu_tmp/hook2.out" 2>&1 ||
  fail "force-igpu falls back to Hybrid when the Integrated restore fails" "$(cat "$gpu_tmp/hook2.out")"
grep -qx -- '-m Hybrid' "$gpu_tmp/hook2.log" ||
  fail "force-igpu requests Hybrid when the Integrated restore cannot be confirmed"
[[ ! -e "$gpu_tmp/run/omarchy-force-igpu-integrated" ]] ||
  fail "force-igpu clears its restore marker after falling back to Hybrid"
pass "force-igpu falls back to Hybrid when the Integrated restore cannot be confirmed"

# omarchy-device-gpu-hybrid: Vfio is a recovery state, not an unknown mode.
cat >"$gpu_tmp/bin/supergfxctl" <<'SH'
#!/bin/sh
printf 'supergfxctl %s\n' "$*" >>"$LOG"
[[ $1 == -g ]] && echo Vfio
SH
printf '#!/bin/sh\nprintf "gum %%s\\n" "$*" >>"$LOG"\nexit 0\n' >"$gpu_tmp/bin/gum"
printf '#!/bin/sh\nprintf "omarchy-system %%s\\n" "$*" >>"$LOG"\n' >"$gpu_tmp/bin/omarchy-system"
chmod +x "$gpu_tmp/bin/supergfxctl" "$gpu_tmp/bin/gum" "$gpu_tmp/bin/omarchy-system"
printf '{\n  "mode": "Vfio",\n  "vfio_enable": true\n}\n' >"$gpu_tmp/etc/supergfxd.conf"
sed -e 's|sudo ||g' \
  -e "s|/etc/|$gpu_tmp/etc/|g" \
  -e "s|/usr/lib/systemd/system-sleep|$gpu_tmp/usr/lib/systemd/system-sleep|g" \
  -e 's| -o root -g root||g' \
  "$ROOT/bin/omarchy-device-gpu-hybrid" >"$gpu_tmp/toggle"
PATH="$gpu_tmp/bin:$ROOT/bin:$PATH" LOG="$gpu_tmp/toggle.log" \
  bash "$gpu_tmp/toggle" >"$gpu_tmp/toggle.out" 2>&1 ||
  fail "hybrid GPU toggle recovers from Vfio" "$(cat "$gpu_tmp/toggle.out")"
grep -Eq '"mode"[[:space:]]*:[[:space:]]*"Integrated"' "$gpu_tmp/etc/supergfxd.conf" ||
  fail "hybrid GPU toggle saves Integrated mode when recovering from Vfio"
[[ -x "$gpu_tmp/usr/lib/systemd/system-sleep/force-igpu" ]] ||
  fail "hybrid GPU toggle installs the force-igpu hook when recovering from Vfio"
grep -qx 'omarchy-system reboot' "$gpu_tmp/toggle.log" ||
  fail "hybrid GPU toggle reboots after recovering from Vfio"
pass "hybrid GPU toggle recovers from Vfio to Integrated"
