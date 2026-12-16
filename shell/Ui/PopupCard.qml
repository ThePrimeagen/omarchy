import QtQuick
import qs.Commons
import qs.Commons as Commons

// Click-driven popup card attached to a bar widget, for details that do
// not fit the bar. Built on KeyboardPanel rather than PopupWindow
// (xdg-popup): an xdg-popup only receives keyboard input after a click
// routes focus through its parent surface, and the bar surface takes no
// keyboard focus, so Escape never reached a handler inside the card and
// the card stayed open. KeyboardPanel primes layer-shell keyboard
// focus on open, so the card is the focused surface and Escape reaches
// it, and it closes on an outside click and coordinates with the bar's
// other popups the way the keyboard panels do.
//
// API is the old PopupCard's: anchorItem, owner, bar, open, padding,
// margin, contentWidth/Height, centerOnBar, borderColor, the fitted
// content helpers, close(), and default content. It grows from the
// widget and fades, and mirrors for right-to-left languages.
KeyboardPanel {
  id: root

  property color borderColor: Commons.Color.popups.border
  // Retained for callers that set it; the card now closes on an outside
  // click and on Escape in either mode.
  property string triggerMode: "click"

  readonly property var popupScreen: screen
  readonly property bool containsMouse: cardHover.hovered

  borderSpec: Border.localOrSurfaceSpec("popups", "border", borderColor, Commons.Color.popups.border, Math.max(1, Style.space(2)))
  focusTarget: escapeCatcher

  // The primed focus target. KeyboardPanel focuses it once the surface
  // maps, so Escape lands here and closes the card. It is the only
  // internal child: the panel's default property is the card content's
  // item list, so the non-item HoverHandler and Shortcut below live
  // inside it rather than beside it, where they would not be items the
  // list can hold and the card would fail to build at all.
  Item {
    id: escapeCatcher
    anchors.fill: parent
    focus: true
    Keys.onEscapePressed: root.close()

    HoverHandler {
      id: cardHover
    }

    // After the user clicks a control inside the card, focus can sit on
    // that control (a Flickable, say) instead of the catcher, where an
    // Escape press would only bubble to the catcher's siblings. A
    // window-scoped Shortcut still reaches the window while it is open.
    Shortcut {
      sequence: "Escape"
      context: Qt.WindowShortcut
      enabled: root.open
      onActivated: root.close()
    }
  }
}
