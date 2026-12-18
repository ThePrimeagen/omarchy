import QtQuick
import Quickshell

ShellRoot {
  id: root

  readonly property string resultPath: Quickshell.env("OMARCHY_QML_TEST_RESULT")
  readonly property string rootPath: Quickshell.env("OMARCHY_PATH")
  property var failures: []
  property var panel: null
  property bool ownerClosed: false

  function fail(message) {
    failures.push(String(message))
  }

  function assertTrue(condition, message) {
    if (!condition) fail(message)
  }

  function shellQuote(value) {
    return "'" + String(value).replace(/'/g, "'\\''") + "'"
  }

  function writeResult() {
    var payload = JSON.stringify({
      ok: failures.length === 0,
      failures: failures,
      ownerClosed: ownerClosed,
      panelOpen: panel ? panel.open : null
    })

    if (resultPath) {
      Quickshell.execDetached(["bash", "-lc", "printf '%s' " + shellQuote(payload) + " > " + shellQuote(resultPath)])
    }
  }

  Item {
    id: host
    width: 800
    height: 600
    Item {
      id: anchor
      width: 40
      height: 20
    }
  }

  QtObject {
    id: fakeBar
    property string position: "top"
    property bool vertical: false
    property int barSize: 26
    property bool barHidden: false
    property bool sessionLocked: false
    property var activePopout: null
    property var clickTargets: []
    property var layoutConfig: ({})
    function barSizeFor(name) { return 26 }
    function popoutAlignOf(owner) { return "" }
    function targetBelongsToWindow(target, window) { return true }
    function requestPopout(owner) {}
    function releasePopout(owner) {}
    function notePopoutCard(card) {}
    function popoutCardFor(owner) { return null }
    function switchPanelFrom(owner, direction) { return false }
    function moduleWidgets(id) { return [] }
    function run(command) {}
  }

  QtObject {
    id: throwingOwner
    property bool popoutSwitchClosing: false
    function close() {
      root.ownerClosed = true
      throw new Error("read-only property write failed")
    }
  }

  Timer {
    interval: 250
    running: true
    onTriggered: {
      try {
        var component = Qt.createComponent("file://" + root.rootPath + "/shell/Ui/KeyboardPanel.qml", Component.PreferSynchronous)
        if (component.status !== Component.Ready) {
          root.fail("KeyboardPanel failed to load: " + component.errorString())
          root.writeResult()
          return
        }
        root.panel = component.createObject(host, {
          anchorItem: anchor,
          bar: fakeBar,
          owner: throwingOwner,
          open: true
        })
        if (!root.panel) {
          root.fail("KeyboardPanel failed to instantiate: " + component.errorString())
          root.writeResult()
          return
        }
        root.assertTrue(root.panel.open === true, "KeyboardPanel starts open")
        checkTimer.restart()
      } catch (error) {
        root.fail("KeyboardPanel setup threw: " + error)
        root.writeResult()
      }
    }
  }

  Timer {
    id: checkTimer
    interval: 150
    running: false
    onTriggered: {
      var threw = null
      try {
        root.panel.close()
      } catch (error) {
        threw = error
      }
      root.assertTrue(threw === null, "KeyboardPanel.close() survives an owner whose close() throws: " + threw)
      root.assertTrue(root.ownerClosed, "KeyboardPanel.close() calls owner.close()")
      root.assertTrue(root.panel.open === false, "KeyboardPanel.open is false after owner.close() throws")
      root.writeResult()
    }
  }
}
