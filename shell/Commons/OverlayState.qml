pragma Singleton
import QtQuick
import Quickshell

// How many exclusive-focus overlays are currently shown, so a bar panel
// underneath one can step aside instead of stealing its keyboard focus.
Singleton {
  id: root

  property int exclusiveCount: 0
  readonly property bool exclusiveOpen: exclusiveCount > 0

  function noteExclusive(open) {
    exclusiveCount = Math.max(0, exclusiveCount + (open ? 1 : -1))
  }
}
