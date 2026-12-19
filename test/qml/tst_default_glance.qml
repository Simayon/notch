import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 100
  height: 70

  QtObject {
    id: model
    property var cfg: ({defaultGlance: "auto", ringWifi: false, ringBluetooth: false, ringActivity: true})
    property bool animate: false
    property bool doNotDisturb: false
    property real batteryLevel: -1
    property bool charging: false
    property bool playing: false
    property real length: 0
    property string artUrl: ""
    property bool hasMedia: false
    property bool timerActive: false
    property int timerRemaining: 0
    property int timerTotal: 90
    property int positionWanted: 0
    property int unread: 2
    property int activeDownloads: 3
    property string centerCueKind: ""
  }

  Notch.CornerRingsCenter {
    id: glance
    island: model
  }


  TestCase {
    name: "CornerRingsGlance"
    when: windowShown

    function select(preference) {
      model.cfg = ({defaultGlance: preference, ringWifi: false, ringBluetooth: false, ringActivity: true})
    }

    function test_activity_toggle_hides_both_pins_but_keeps_alerts() {
      model.hasMedia = true
      model.timerRemaining = 90
      model.timerActive = true
      select("now-playing")
      compare(glance.face, "media")
      model.cfg = ({defaultGlance: "now-playing", ringActivity: false})
      compare(glance.text, "2")
      model.cfg = ({defaultGlance: "focus-timer", ringActivity: false})
      compare(glance.text, "2")
      model.centerCueKind = "batteryCritical"
      compare(glance.text, "⚠")
      model.centerCueKind = ""
      select("focus-timer")
      compare(glance.text, "1:30")
      model.timerActive = false
      model.hasMedia = false
      select("auto")
    }

    function test_lens_owns_countdown_without_hiding_center_cues() {
      const center = glance
      const oldDownloads = model.activeDownloads
      model.activeDownloads = 0
      model.timerRemaining = 135
      model.timerActive = true
      select("focus-timer")
      compare(center.text, "2:15")
      center.timerShownInLens = true
      compare(center.text, "2")
      model.centerCueKind = "batteryCritical"
      compare(center.text, "⚠")
      model.centerCueKind = ""
      select("auto")
      model.activeDownloads = 3
      compare(center.face, "downloads")
      center.timerShownInLens = false
      select("focus-timer")
      compare(center.text, "2:15")
      model.timerActive = false
      model.activeDownloads = oldDownloads
      select("auto")
    }

    function test_live_center_switches_and_restores_pinned_glance() {
      const center = glance
      compare(center.face, "downloads")
      compare(center.text, "\u{F01DA}3")
      model.activeDownloads = 2
      model.centerCueKind = "downloadComplete"
      compare(center.text, "✓")
      model.centerCueKind = ""
      compare(center.text, "\u{F01DA}2")
      model.activeDownloads = 0
      compare(center.text, "2")
      model.activeDownloads = 3
      select("now-playing")
      compare(center.text, "2")
      model.hasMedia = true
      compare(center.face, "media")
      model.centerCueKind = "downloadComplete"
      compare(center.text, "✓")
      model.centerCueKind = ""
      compare(center.face, "media")

      select("focus-timer")
      compare(center.text, "2")
      model.timerRemaining = 90
      model.timerActive = true
      compare(center.text, "1:30")
      model.timerRemaining = 89
      compare(center.text, "1:29")
      model.timerActive = false
      compare(center.text, "2")
    }
  }
}
