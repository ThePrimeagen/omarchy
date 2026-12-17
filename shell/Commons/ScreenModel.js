// A placeholder screen or Hyprland's synthetic FALLBACK output exists briefly
// while outputs change and cannot back a bar panel or layer surface.
function isRealScreen(candidate) {
  return !!candidate && !!candidate.name && candidate.name !== "FALLBACK"
    && candidate.width > 0 && candidate.height > 0
}

function realScreens(screens) {
  return (screens || []).filter(isRealScreen)
}

if (typeof module !== "undefined") {
  module.exports = { isRealScreen: isRealScreen, realScreens: realScreens }
}
