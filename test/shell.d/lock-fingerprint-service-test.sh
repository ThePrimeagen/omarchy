#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

# Exercise the real service handlers without PAM or a compositor. In particular,
# the wake must not depend on a LockView key or pointer handler being invoked.
run_node_test <<'JS'
const fs = require('fs')
const vm = require('vm')
const qml = fs.readFileSync(path.join(root, 'shell/plugins/lock/Service.qml'), 'utf8')
function bodyAfter(source, marker) {
  const start = source.indexOf(marker)
  if (start < 0) throw new Error('Missing ' + marker)
  const open = source.indexOf('{', start)
  let depth = 1, end = open + 1
  for (; depth && end < source.length; end++) {
    if (source[end] === '{') depth++
    if (source[end] === '}') depth--
  }
  return source.slice(open + 1, end - 1)
}
function timer() {
  return { running: false, interval: 0, restarts: 0,
    restart() { this.running = true; this.restarts++ },
    stop() { this.running = false } }
}
const monitor = qml.slice(qml.indexOf('id: lockIdleMonitor'))
const inputChanged = bodyAfter(monitor, 'onIsIdleChanged:')
const blankTimer = qml.slice(qml.indexOf('id: idleBlankTimer'))
const blank = bodyAfter(blankTimer, 'onTriggered:')
const state = {
  Date, Math, FingerprintModel: requireFromRoot('shell/plugins/lock/FingerprintModel.js'),
  lockRequested: true, authenticatingPassword: false, fingerprintConfigured: true,
  fingerprintAuthenticating: false, fingerprintPaused: false, fingerprintSleptWhilePaused: false,
  fingerprintRetryDueMs: Date.now() - 1000, fingerprintRetryBackoffMs: 250,
  fingerprintLastNudgeMs: 0, fingerprintLastSettleMs: 0,
  fingerprintRetryTimer: timer(), fingerprintResumeTimer: timer(), idleBlankTimer: timer(),
  wakeCoalesceTimer: timer(), fingerprintPam: { active: false },
  detached: [], events: [],
  logEvent(event) { state.events.push(event) },
  isIdle: true
}
state.Quickshell = { execDetached(command) { state.detached.push(command) } }
state.root = state
state.lockIdleMonitor = {
  get enabled() { return vm.runInContext(monitor.match(/enabled: ([^\n]+)/)[1], context) },
  get isIdle() { return state.isIdle }
}
state.idleBlankTimer.idleMs = Number(blankTimer.match(/idleMs: (\d+)/)[1])
state.idleBlankTimer.resumeMs = Number(blankTimer.match(/resumeMs: (\d+)/)[1])
state.resumeMs = state.idleBlankTimer.resumeMs
const context = vm.createContext(state)
for (const name of ['armBlankTimer', 'armFingerprintRetry', 'pauseFingerprint', 'resumeFingerprint', 'nudgeFingerprint', 'runWake', 'runBlank']) {
  const marker = 'function ' + name + '('
  const start = qml.indexOf(marker)
  const signature = qml.slice(start, qml.indexOf('{', start))
  vm.runInContext(signature + '{' + bodyAfter(qml, marker) + '}', context)
}
function fireBlankTimer() {
  state.idleBlankTimer.running = false
  state.armedAt = state.idleBlankTimer.armedAt
  state.interval = state.idleBlankTimer.interval
  vm.runInContext('(function() {' + blank + '})()', context)
}
function input(idle) {
  state.isIdle = idle
  vm.runInContext('(function() {' + inputChanged + '})()', context)
}
function detachedMatching(fragment) {
  return state.detached.filter(args => args.some(part => part.includes(fragment))).length
}
function blankExecs() { return detachedMatching('omarchy-brightness-display off') }
function wakeExecs() { return detachedMatching('omarchy-system-wake') }

state.armBlankTimer()
fireBlankTimer()
assert(state.fingerprintPaused && blankExecs() === 1, 'the countdown blanks and pauses retries once input is idle')
assert(state.events.includes('blank-requested'), 'a blank is visible as a status event')
fireBlankTimer()
assertEqual(blankExecs(), 2, 'a later blank still spawns while an earlier one never exits')
input(false)
assert(!state.fingerprintPaused && state.wakeCoalesceTimer.running && wakeExecs() === 1, 'compositor-only input wakes the paused reader')
assert(state.fingerprintRetryTimer.running && state.fingerprintRetryTimer.interval === 250, 'compositor-only wake schedules the existing 250 ms retry')
assertEqual(state.idleBlankTimer.interval, state.idleBlankTimer.idleMs, 'compositor-only wake arms the normal blank countdown')

const retries = state.fingerprintRetryTimer.restarts
state.wakeCoalesceTimer.running = false
input(true)
input(false)
assertEqual(state.fingerprintRetryTimer.restarts, retries, 'input while lit adds no fingerprint attempts')
assert(!state.wakeCoalesceTimer.running, 'input while lit issues no redundant wake command')

const blanksBefore = blankExecs()
fireBlankTimer()
assert(!state.fingerprintPaused && blankExecs() === blanksBefore, 'the countdown does not blank while input is still active')
assert(!state.idleBlankTimer.running, 'a deferred blank leaves the countdown stopped')
input(true)
assert(state.fingerprintPaused && blankExecs() === blanksBefore + 1, 'the idle monitor blanks once the quiet window ends')

state.idleBlankTimer.running = false
state.armBlankTimer(state.resumeMs)
state.idleBlankTimer.armedAt = Date.now() - (state.resumeMs - 1000)
state.wakeCoalesceTimer.running = false
input(false)
assert(state.wakeCoalesceTimer.running, 'input during the post-resume window wakes the reader')
assertEqual(state.idleBlankTimer.interval, state.idleBlankTimer.idleMs, 'input near the end of the post-resume window does not restart the longer window')

state.idleBlankTimer.stop()
input(true)
state.lockRequested = false
state.pauseFingerprint()
state.wakeCoalesceTimer.running = false
input(false)
assert(state.fingerprintPaused && !state.wakeCoalesceTimer.running, 'input after unlocking cannot resume fingerprint')
assert(!state.lockIdleMonitor.enabled, 'the input monitor is disabled outside the lock')

state.detached.length = 0
state.lockRequested = true
state.wakeCoalesceTimer.running = false
state.runWake()
state.runWake()
assertEqual(wakeExecs(), 1, 'a wake burst spawns one wake command')
state.runWake(0, true)
assertEqual(wakeExecs(), 2, 'unlock or a lost lock bypasses wake coalescing')
JS

require_quickshell "lock fingerprint service test"

qml_fixture_scratch
for command in omarchy-system-wake omarchy-brightness-keyboard omarchy-brightness-display; do
  printf '#!/bin/bash\nexit 0\n' > "$QML_FIXTURE_TMP/bin/$command"
  chmod +x "$QML_FIXTURE_TMP/bin/$command"
done

run_qml_fixture lock-fingerprint-service "fingerprint service handles enrollment, failures and recovery" Ui Commons
