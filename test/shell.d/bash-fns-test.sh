#!/bin/bash

set -euo pipefail

source "$(dirname "$0")/base-test.sh"
source "$ROOT/default/bash/fns/worktrees"
source "$ROOT/default/bash/fns/rsyncing"
source "$ROOT/default/bash/fns/ssh-port-forwarding"

work=$(mktemp -d)
watch_pid=""
fwd_pids=()
cleanup() {
  [[ -n $watch_pid ]] && kill "$watch_pid" 2>/dev/null || true
  for pid in "${fwd_pids[@]}"; do
    kill "$pid" 2>/dev/null || true
  done
  rm -rf -- "$work"
}
trap cleanup EXIT

# Stub mise and gum so worktree tests stay self-contained
mise_log="$work/mise.log"
mise() { printf '%s\n' "$*" >>"$mise_log"; }
gum() { return 0; }

# 1. ga aborts without running mise trust or changing cwd when git worktree add fails
mkdir -p "$work/repo"
(
  cd "$work/repo"
  git init -q
  git config user.email test@example.com
  git config user.name Test
  git commit -q --allow-empty -m init

  if ga "" >/dev/null 2>&1; then
    exit 1
  fi

  # Create a branch first so `ga` fails on duplicate branch
  git branch taken
  : >"$mise_log"
  before="$PWD"
  if ga taken >/dev/null 2>&1; then
    exit 1
  fi
  [[ $PWD == $before ]] || exit 1
  [[ ! -s $mise_log ]] || exit 1
) || fail "ga returns non-zero without calling mise trust or changing cwd when git worktree add fails"
pass "ga returns non-zero without calling mise trust or changing cwd when git worktree add fails"

# 2. ga + gd support branch names containing `/`
(
  cd "$work/repo"
  ga "feat/sub" >/dev/null 2>&1
  [[ $PWD == "$work/repo--feat-sub" ]] || exit 1
  [[ $(git branch --show-current) == "feat/sub" ]] || exit 1
  gd >/dev/null 2>&1
  [[ $PWD == "$work/repo" ]] || exit 1
  [[ ! -d "$work/repo--feat-sub" ]] || exit 1
  ! git show-ref --verify --quiet refs/heads/feat/sub
) || fail "ga and gd create and cleanly remove worktrees for branches containing /"
pass "ga and gd create and cleanly remove worktrees for branches containing /"

# 3. gd on detached HEAD removes worktree without deleting an unrelated slug-matching branch
(
  cd "$work/repo"
  git branch "feat-sub"
  ga "feat/sub" >/dev/null 2>&1
  git switch --detach -q
  gd >/dev/null 2>&1
  [[ $PWD == "$work/repo" ]] || exit 1
  [[ ! -d "$work/repo--feat-sub" ]] || exit 1
  git show-ref --verify --quiet refs/heads/feat-sub
  git show-ref --verify --quiet refs/heads/feat/sub
) || fail "gd on detached HEAD removes worktree without deleting an unrelated branch"
pass "gd on detached HEAD removes worktree without deleting an unrelated branch"

# 4. gd aborts when ../$root does not exist without invoking git worktree remove
mkdir -p "$work/orphan--branch"
git_log="$work/git.log"
(
  cd "$work/orphan--branch"
  : >"$git_log"
  git() {
    printf '%s\n' "$*" >>"$git_log"
    [[ $1 == "branch" ]] && return 0
    return 99
  }
  if gd >/dev/null 2>&1; then
    exit 1
  fi
  ! grep -q '^worktree remove' "$git_log"
) || fail "gd aborts when parent root directory is missing without invoking git worktree remove"
pass "gd aborts when parent root directory is missing without invoking git worktree remove"

# 5. lsw preserves source and destination paths containing spaces
bash -c 'sleep 30; :' rsw-watch "$work/my src dir" "host:/tmp/my dest dir" &
watch_pid=$!
sleep 0.05
lsw_out=$(lsw)
grep -Fq "$watch_pid: $work/my src dir -> host:/tmp/my dest dir" <<<"$lsw_out" ||
  fail "lsw parses paths with spaces accurately" "$lsw_out"
pass "lsw parses paths with spaces accurately"

# 6. rsw rejects empty, missing, and non-directory sources without starting a watcher
rsw_log="$work/rsw.log"
: >"$work/not-a-dir"
(
  export XDG_RUNTIME_DIR="$work/runtime"
  : >"$rsw_log"
  setsid() { printf 'setsid %s\n' "$*" >>"$rsw_log"; }
  rsync() { printf 'rsync %s\n' "$*" >>"$rsw_log"; }
  inotifywait() { printf 'inotifywait %s\n' "$*" >>"$rsw_log"; }

  out=""
  if out=$(rsw "" "host:/tmp/dest" 2>&1); then
    exit 1
  fi
  [[ $out == "Usage: rsw <source> <destination>" ]] || exit 1

  for src in "$work/missing" "$work/missing/" "$work/not-a-dir"; do
    out=""
    if out=$(rsw "$src" "host:/tmp/dest" 2>&1); then
      exit 1
    fi
    [[ $out == "Error: $src is not a directory." ]] || exit 1
  done

  [[ ! -s $rsw_log ]] || exit 1
  [[ ! -e $work/runtime ]] || exit 1
) || fail "rsw rejects empty, missing, and non-directory sources without starting a watcher"
pass "rsw rejects empty, missing, and non-directory sources without starting a watcher"

# 7. rsw accepts root directory paths without stripping / to empty
(
  export XDG_RUNTIME_DIR="$work/runtime-root"
  setsid() { printf 'setsid %s\n' "$*" >>"$rsw_log"; }
  rsync() { printf 'rsync %s\n' "$*" >>"$rsw_log"; }
  inotifywait() { printf 'inotifywait %s\n' "$*" >>"$rsw_log"; }

  for src in "/" "///"; do
    : >"$rsw_log"
    out=$(rsw "$src" "host:/tmp/dest" 2>&1)
    [[ $out == "Watching / -> host:/tmp/dest" ]] || exit 1
    grep -Fq -- "rsw-watch / host:/tmp/dest" "$rsw_log" || exit 1
  done
) || fail "rsw accepts root directory paths without stripping / to empty"
pass "rsw accepts root directory paths without stripping / to empty"

spawn_fwd() {
  bash -c 'exec -a "$1" sleep 30' _ "$1" &
  fwd_pids+=("$!")
}

alive() {
  local state
  [[ -r /proc/$1/stat ]] || return 1
  read -r _ _ state _ 2>/dev/null <"/proc/$1/stat" || return 1
  [[ $state != Z ]]
}

# 8. dip and lip match only real ssh forwards, including wrappers and absolute paths
port=59311
spawn_fwd "notssh -L $port:localhost:$port"
decoy=$!
spawn_fwd "ssh -f -N -L $port:localhost:$port host"
std=$!
spawn_fwd "/usr/bin/ssh -f -N -L $port:localhost:$port host"
abspath=$!
spawn_fwd "ssh -L $port:localhost:$port host"
manual=$!
spawn_fwd "sudo ssh -f -N -L $port:localhost:$port host"
sudo_fwd=$!
spawn_fwd "env ssh -f -N -L $port:localhost:$port host"
env_fwd=$!
spawn_fwd "ssh -f -N -L $port:localhost:${port}0 host"
prefix=$!
sleep 0.2
for pid in "$std" "$abspath" "$manual" "$sudo_fwd" "$env_fwd" "$prefix" "$decoy"; do
  alive "$pid" || fail "test process stays alive before dip" "$pid"
done
lip_out=$(lip)
dip "$port" >/dev/null 2>&1 || fail "dip succeeds for valid port"
sleep 0.1
for pid in "$std" "$abspath" "$manual" "$sudo_fwd" "$env_fwd"; do
  alive "$pid" && fail "dip stops ssh forward" "$pid"
done
for pid in "$decoy" "$prefix"; do
  alive "$pid" || fail "dip spares unrelated and prefix-port processes" "$pid"
done
for pid in "$std" "$abspath" "$manual" "$sudo_fwd" "$env_fwd"; do
  grep -q "^$pid " <<<"$lip_out" || fail "lip lists ssh forward" "$lip_out"
done
grep -q "^$decoy " <<<"$lip_out" && fail "lip skips non-ssh decoy" "$lip_out"
pass "dip and lip match only real ssh forwards, including wrappers and absolute paths"

# 9. dip rejects invalid ports with a non-zero status without touching processes
if dip "1|nomatch" >/dev/null 2>&1; then
  fail "dip rejects an invalid port"
fi
if dip 70000 >/dev/null 2>&1; then
  fail "dip rejects an out-of-range port"
fi
alive "$decoy" || fail "invalid port leaves processes untouched"
pass "dip rejects invalid ports with a non-zero status"
