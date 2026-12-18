import QtQuick
import Quickshell
import Quickshell.Networking
import qs.Commons
import qs.Commons as Commons
import "mocks"
import "network" as Network

// Drops the selected access point from a scan, then removes the Wi-Fi device
// entirely, while its password prompt is open. The prompt must close and stop
// blocking panel keyboard navigation in both cases.
ShellRoot {
  id: test
  property bool failed: false
  function check(ok, message) {
    if (!ok) {
      failed = true
      console.log("RESULT fail " + message)
    }
  }

  component Net: QtObject {
    property string name
    property bool connected: false
    property bool known: false
    property bool stateChanging: false
    property real signalStrength: 0.5
    property int security: WifiSecurityType.Wpa2Psk
    property int calls: 0
    signal connectionFailed(int reason)
    function connect() { calls++ }
    function connectWithPsk(psk) { calls++ }
    function disconnect() { calls++ }
    function forget() { calls++ }
  }

  property Net home: Net { name: "Home"; known: true; signalStrength: 0.9 }
  property Net cafe: Net { name: "Cafe"; signalStrength: 0.3 }
  property var scan: ({ values: [home, cafe] })

  Item {
    Network.Panel {
      id: panel
      bar: QtObject {
        property color foreground: Commons.Color.foreground
        property color barForeground: Commons.Color.foreground
        property color urgent: Commons.Color.urgent
        property string fontFamily: Style.font.family
        property string position: "top"
        property int barSize: 24
        property bool vertical: false
        property bool foregroundAnimationEnabled: false
        property var activePopout: null
        function requestPopout(owner) { activePopout = owner }
        function releasePopout(owner) { activePopout = null }
        function registerClickTarget(target) {}
        function unregisterClickTarget(target) {}
        function hideTooltip(target) {}
        function showTooltip(target, text) {}
      }
    }
  }

  property var steps: [
    function() {
      NetworkMock.wifi.networks = test.scan
    },
    function() {
      check(panel.wifiIndexForSsid("Cafe") >= 0, "Cafe is listed before the prompt opens")
      check(panel.testEnsureContent() !== null, "panel content builds on demand")
      panel.openPasswordPrompt("Cafe")
      check(panel.passwordSsid === "Cafe", "password prompt opens on the selected network")
      check(panel.testKeys.blocked, "an open password prompt blocks panel keyboard navigation")
      NetworkMock.wifi.networks = { values: [home] }
    },
    function() {
      check(panel.wifiIndexForSsid("Cafe") < 0, "the selected access point leaves the scan")
      check(panel.passwordSsid === "", "losing the selected access point closes its password prompt")
      check(!panel.testKeys.blocked, "closing the lost prompt restores panel keyboard navigation")
      NetworkMock.wifi.networks = test.scan
    },
    function() {
      check(panel.wifiIndexForSsid("Cafe") >= 0, "the access point returns in a later scan")
      panel.openPasswordPrompt("Cafe")
      check(panel.passwordSsid === "Cafe" && panel.testKeys.blocked, "a second prompt opens for the device-loss check")
      NetworkMock.devices = { values: [] }
    },
    function() {
      check(!panel.wifiDevice, "the Wi-Fi device is gone")
      check(panel.passwordSsid === "", "losing the Wi-Fi device closes the password prompt")
      check(!panel.testKeys.blocked, "losing the Wi-Fi device restores panel keyboard navigation")
      testTimer.stop()
      if (!test.failed) console.log("RESULT pass")
      Qt.quit()
    }
  ]
  property int step: 0

  Timer {
    id: testTimer
    interval: 100
    running: true
    repeat: true
    onTriggered: {
      if (test.step < test.steps.length) test.steps[test.step++]()
    }
  }
}
