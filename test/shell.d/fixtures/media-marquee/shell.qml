import QtQuick
import Quickshell
import qs.Commons
import qs.Ui

// Drives the real media bar widget through the title arrival that froze the
// marquee on startup and through a long-to-short change, verifying the label
// moves on the first scroll cycle and a short title returns to the left edge.
ShellRoot {
  id: root

  readonly property string resultPath: Quickshell.env("OMARCHY_QML_TEST_RESULT")
  readonly property string rootPath: Quickshell.env("OMARCHY_PATH")
  property var failures: []
  property var widget: null
  property var label: null
  property real firstX: 0
  property bool wroteResult: false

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
    if (wroteResult) return
    wroteResult = true
    var payload = JSON.stringify({
      ok: failures.length === 0,
      failures: failures
    })

    if (resultPath) {
      Quickshell.execDetached(["bash", "-lc", "printf '%s' " + shellQuote(payload) + " > " + shellQuote(resultPath)])
    }
  }

  function findDescendant(node, predicate, seen) {
    if (!node) return null
    if (!seen) seen = []
    if (seen.indexOf(node) !== -1) return null
    seen.push(node)
    if (predicate(node)) return node
    var lists = []
    if (node.children) lists.push(node.children)
    if (node.data) lists.push(node.data)
    for (var i = 0; i < lists.length; i++) {
      for (var j = 0; j < lists[i].length; j++) {
        var hit = root.findDescendant(lists[i][j], predicate, seen)
        if (hit) return hit
      }
    }
    return null
  }

  function sampleMarquee() {
    root.label = root.findDescendant(root.widget, function(n) {
      return ("text" in n) && typeof n.text === "string" && n.text.indexOf("Test Artist") >= 0
    })
    if (!root.label) {
      root.fail("omarchy.media exposes the marquee label")
      root.writeResult()
      return
    }
    root.firstX = root.label.x
    secondSampleTimer.start()
  }

  function checkMarquee() {
    root.assertTrue(Math.abs(root.label.x - root.firstX) > 0.5,
      "omarchy.media marquee moves on its first scroll cycle (x " + root.firstX + " -> " + root.label.x + ")")
    mockPlayer.trackTitle = "Short"
    mockPlayer.trackArtist = ""
    resetTimer.start()
  }

  function checkReset() {
    root.assertTrue(root.label.x === 0,
      "omarchy.media parks a short title at the left edge (x=" + root.label.x + ")")
    root.assertTrue(root.widget.scrolling === false,
      "omarchy.media stops scrolling a short title")
    root.writeResult()
  }

  PanelWindow {
    id: mediaWindow
    visible: true
    color: "transparent"
    implicitWidth: 320
    implicitHeight: 40

    Item {
      id: mediaWindowHost
      anchors.fill: parent
    }
  }

  QtObject {
    id: mockPlayer
    property string trackTitle: "A Very Long Media Track Title That Exceeds The Maximum Marquee Width"
    property string trackArtist: "Test Artist"
    property bool isPlaying: true
  }

  QtObject {
    id: mockMediaService
    property var activePlayer: null
    property var sourcePlayers: []
    function playerKey(player) { return "mock" }
    function runAction(action, feedback, key) {}
    function selectPlayer(key) {}
  }

  QtObject {
    id: mockShell
    property var bar: fakeBar
    property var barConfig: ({ position: "top" })
    property var shellConfig: ({ version: 1, idle: {}, plugins: [], bar: { layout: { left: [], center: [], right: [] } } })
    function firstPartyServiceFor(id) { return id === "omarchy.media" ? mockMediaService : null }
    function serviceFor(id) { return null }
    function summon(id, payloadJson) { return true }
    function hide(id) { return true }
    function toggle(id, payloadJson) { return true }
    function updateEntryInline(moduleName, settings) { return true }
  }

  QtObject {
    id: fakeBar
    property bool vertical: false
    property bool barHidden: false
    property bool sessionLocked: false
    property int barSize: 26
    property string omarchyPath: root.rootPath
    property string fontFamily: "monospace"
    property color foreground: "white"
    property color barForeground: "white"
    property bool foregroundAnimationEnabled: true
    property color background: "black"
    property color urgent: "red"
    property var shell: mockShell
    function run(command) {}
    function showTooltip(target, text) {}
    function hideTooltip(target) {}
    function requestPopout(owner) {}
    function releasePopout(owner) {}
    function registerClickTarget(target) {}
    function unregisterClickTarget(target) {}
  }

  Timer {
    interval: 1
    running: true
    repeat: false
    onTriggered: {
      try {
        var component = Qt.createComponent("file://" + root.rootPath + "/shell/plugins/services/media/BarWidget.qml", Component.PreferSynchronous)
        if (component.status !== Component.Ready) {
          root.fail("omarchy.media failed to load: " + component.errorString())
          root.writeResult()
          return
        }
        root.widget = component.createObject(mediaWindowHost, { width: 320, height: 30 })
        if (!root.widget) {
          root.fail("omarchy.media failed to instantiate: " + component.errorString())
          root.writeResult()
          return
        }
        root.widget.bar = fakeBar
        titleTimer.start()
      } catch (error) {
        root.fail("media marquee fixture threw: " + error)
        root.writeResult()
      }
    }
  }

  Timer {
    id: titleTimer
    interval: 200
    repeat: false
    onTriggered: {
      mockMediaService.activePlayer = mockPlayer
      sampleTimer.start()
    }
  }

  Timer {
    id: sampleTimer
    interval: 300
    repeat: false
    onTriggered: root.sampleMarquee()
  }

  Timer {
    id: secondSampleTimer
    interval: 350
    repeat: false
    onTriggered: root.checkMarquee()
  }

  Timer {
    id: resetTimer
    interval: 100
    repeat: false
    onTriggered: root.checkReset()
  }

  Timer {
    interval: 4000
    running: true
    repeat: false
    onTriggered: {
      if (!root.wroteResult) {
        root.fail("media marquee fixture timed out")
        root.writeResult()
      }
    }
  }
}
