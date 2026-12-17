// omarchy-brightness-display's steps for the brightness keys: 1% at or below
// 5%, otherwise 5%. The target is a raw level so each press moves at least one
// step and brightnessctl's percentage rounding cannot stall it.
function brightnessKeyTarget(action, level, max) {
  var current = Math.round(100 * level / max)
  var raise = action === "raise"
  var target = raise
    ? Math.min(current < 5 ? current + 1 : current + 5, 100)
    : Math.max(current <= 5 ? current - 1 : current - 5, 1)
  var raw = Math.round(target * max / 100)
  return raise ? Math.min(Math.max(raw, level + 1), max) : Math.max(Math.min(raw, level - 1), 0)
}

if (typeof module !== "undefined") {
  module.exports = {
    brightnessKeyTarget: brightnessKeyTarget
  }
}
