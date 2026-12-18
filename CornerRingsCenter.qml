import QtQuick
import qs.Commons
import qs.Commons as Commons
import "CornerGlanceModel.js" as CornerGlanceModel

// The centre temporarily shows the highest-priority live cue.
Text {
  id: root
  required property var island
  property bool rings: true
  property bool focusFinishCheck: false
  property real scaleFactor: 1
  readonly property bool animate: !!island?.animate
  readonly property var cfg: island?.cfg ?? ({})
  readonly property int unread: island?.unread ?? 0
  readonly property bool centreCount: cfg.ringCount !== false
  readonly property bool activityEnabled: cfg.ringActivity === true
  function clock(seconds) {
    return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0")
  }
  readonly property string cue: root.island?.centerCueKind || ""
  readonly property int downloads: root.island?.activeDownloads || 0
  readonly property string face: CornerGlanceModel.centerKind(root.cfg.defaultGlance, cue,
    !root.animate || root.focusFinishCheck, downloads, root.unread,
    root.activityEnabled && !!root.island?.hasMedia, root.activityEnabled && !!root.island?.timerActive)
  property int seconds: 0
  function refreshTime() {
    if (face !== "timer") return
    seconds = Math.ceil(root.island.timerRemainingAt(Date.now()) / 1000)
  }
  onFaceChanged: refreshTime()
  onVisibleChanged: if (visible) refreshTime()
  Component.onCompleted: refreshTime()
  Connections {
    target: root.island
    function onTimerRemainingChanged() { root.refreshTime() }
    function onTimerRunningChanged() { root.refreshTime() }
  }
  Timer {
    interval: 250
    repeat: true
    running: root.visible && root.face === "timer" && !!root.island?.timerRunning
    onTriggered: root.refreshTime()
  }
  visible: root.rings && face !== "agent"
    && (face !== "unread" || (root.centreCount && root.unread > 0))
  width: Style.space(20) * root.scaleFactor
  horizontalAlignment: Text.AlignHCenter
  fontSizeMode: Text.HorizontalFit
  minimumPixelSize: 6
  textFormat: Text.PlainText
  text: face === "warning" ? "⚠" : face === "done" ? "✓"
    : face === "downloads" ? "↓" + Math.min(downloads, 99)
    : face === "timer" ? root.clock(seconds)
    : face === "media" ? "󰝚" : root.unread > 99 ? "99+" : String(root.unread)
  color: face === "warning" ? (cue === "batteryCritical" ? Commons.Color.urgent : Commons.Color.warning)
    : face === "done" ? Commons.Color.pick("island.success", "#48b97e") : Commons.Color.bar.text
  font.family: Style.font.family
  font.bold: true
  font.pixelSize: Math.round((face === "timer" || root.unread > 9 ? Style.font.caption : Style.font.body) * root.scaleFactor)
}
