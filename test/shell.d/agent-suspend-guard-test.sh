#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

guard="$ROOT/bin/omarchy-agent-suspend-guard"
expected_notice=$(jq -r '."agents.suspended"' "$ROOT/default/i18n/en/cli.json")

# A command that runs to completion keeps its exit status.
status=0
OMARCHY_PATH="$ROOT" PATH="$ROOT/bin:$PATH" \
  bash "$guard" bash -c 'printf "AGENT_DONE\n"; exit 7' >"$test_tmp/done-output" || status=$?
[[ $status == 7 ]] || fail "suspend guard preserves the command's exit status" "got $status"
[[ $(<"$test_tmp/done-output") == "AGENT_DONE" ]] || fail "suspend guard runs the command in the terminal"
pass "suspend guard runs a command and keeps its exit status"

# The agent owns a raw terminal; Ctrl+Z stops it, the guard restores a usable
# terminal and resumes the same job on Enter (or a typed line) every time.
OMARCHY_PATH="$ROOT" PATH="$ROOT/bin:$PATH" \
  OMARCHY_LANGUAGE_FILE="$test_tmp/no-language" \
  python3 - "$guard" "$expected_notice" <<'PY' || fail "suspend guard resumes a stopped agent"
import fcntl, os, pty, select, signal, sys, termios, time

guard, expected_notice = sys.argv[1:3]
agent = r'''
import signal, sys, termios, time, tty
fd = sys.stdin.fileno()
tty.setraw(fd)
attrs = termios.tcgetattr(fd)
attrs[3] |= termios.ISIG
termios.tcsetattr(fd, termios.TCSANOW, attrs)
resumes = 0
def cont(sig, frame):
    global resumes
    resumes += 1
    print(f"\r\nAGENT_RESUMED {resumes}", flush=True)
    if resumes >= 2:
        raise SystemExit(0)
signal.signal(signal.SIGCONT, cont)
print("AGENT_READY", flush=True)
while True:
    time.sleep(0.05)
'''

master, slave = pty.openpty()
pid = os.fork()
if pid == 0:
    os.close(master)
    os.setsid()
    os.dup2(slave, 0)
    os.dup2(slave, 1)
    os.dup2(slave, 2)
    if slave > 2:
        os.close(slave)
    try:
        fcntl.ioctl(0, termios.TIOCSCTTY, 0)
    except OSError:
        pass
    os.execvp('bash', ['bash', guard, 'python3', '-c', agent])
os.close(slave)

buf = b''
def drain(seconds):
    global buf
    end = time.time() + seconds
    while time.time() < end:
        ready, _, _ = select.select([master], [], [], 0.05)
        if not ready:
            continue
        try:
            chunk = os.read(master, 4096)
        except OSError:
            return
        if not chunk:
            return
        buf += chunk

def wait_for(token, timeout=4):
    deadline = time.time() + timeout
    while time.time() < deadline:
        if token in buf:
            return True
        drain(0.05)
    return token in buf

try:
    assert wait_for(b'AGENT_READY'), f'agent did not start: {buf!r}'
    os.write(master, b'\x1a')
    assert wait_for(expected_notice.encode(), 2), f'no resume prompt after Ctrl+Z: {buf!r}'
    os.write(master, b'fg\r')
    assert wait_for(b'AGENT_RESUMED 1', 2), f'agent did not resume on a typed line: {buf!r}'

    os.write(master, b'\x1a')
    deadline = time.time() + 2
    while time.time() < deadline and buf.count(expected_notice.encode()) < 2:
        drain(0.05)
    assert buf.count(expected_notice.encode()) >= 2, f'no second resume prompt: {buf!r}'
    os.write(master, b'\r')
    assert wait_for(b'AGENT_RESUMED 2', 2), f'agent did not resume on Enter: {buf!r}'

    deadline = time.time() + 2
    status = None
    while time.time() < deadline:
        drain(0.05)
        done, status = os.waitpid(pid, os.WNOHANG)
        if done:
            break
    else:
        raise AssertionError(f'guard did not exit after the agent finished: {buf!r}')
    assert os.waitstatus_to_exitcode(status) == 0, f'guard exited {status}: {buf!r}'
finally:
    try:
        os.killpg(pid, signal.SIGKILL)
    except OSError:
        pass
PY
pass "suspend guard resumes a stopped agent after Ctrl+Z, repeatedly"
