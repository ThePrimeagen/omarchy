import QtQuick

// The search line of a keyboard-driven panel. It is a TextInput because Qt
// hands input-method text (fcitx5 composing Japanese, Chinese or Korean) only
// to text-input items; a Text fed by Keys.onPressed never receives it.
TextInput {
  id: root

  // Sees every key first; whatever it leaves unaccepted is typed here.
  property Item keyHandler: null

  // Lone Alt/Ctrl presses and releases, for a panel tracking the modifier held now.
  signal modifierPressed(int modifier)
  signal modifierReleased(int modifier)

  focus: true
  clip: true
  Keys.priority: Keys.BeforeItem
  Keys.forwardTo: keyHandler ? [keyHandler] : []
  // Alt and Super chords are shortcuts, never text.
  Keys.onPressed: function(event) {
    if (event.key === Qt.Key_Alt) root.modifierPressed(Qt.AltModifier)
    else if (event.key === Qt.Key_Control) root.modifierPressed(Qt.ControlModifier)
    if (event.modifiers & (Qt.AltModifier | Qt.MetaModifier)) event.accepted = true
  }
  Keys.onReleased: function(event) {
    if (event.key === Qt.Key_Alt) root.modifierReleased(Qt.AltModifier)
    else if (event.key === Qt.Key_Control) root.modifierReleased(Qt.ControlModifier)
  }

  // Append-only: the panel owns Left and Right, so the caret stays hidden at
  // the end. An empty delegate holds it hidden; cursorVisible returns on focus.
  cursorDelegate: Item {}
  onCursorPositionChanged: if (cursorPosition !== length) cursorPosition = length
  onSelectedTextChanged: if (selectedText) deselect()
}
