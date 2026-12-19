import QtQuick
import qs.Commons
import qs.Commons as Commons

Text {
  id: root
  property string cue: ""
  property bool animate: false
  property bool fromRight: true
  property string description: ""
  readonly property bool connected: cue === "usbAdded"
  readonly property bool active: connected || cue === "usbRemoved"
  readonly property real travel: Style.space(7) * (fromRight ? 1 : -1)
  property real offset: 0
  property real alpha: 1

  visible: active
  opacity: alpha
  transform: Translate { x: root.offset }
  textFormat: Text.PlainText
  text: "\u{F0553}"
  Accessible.name: description
  font.family: Style.font.family
  font.pixelSize: Style.font.body
  color: Commons.Color.bar.text

  onCueChanged: {
    enter.stop()
    leave.stop()
    offset = 0
    alpha = 1
    if ((cue !== "usbAdded" && cue !== "usbRemoved") || !animate) return
    if (cue === "usbAdded") {
      offset = travel
      alpha = 0
      enter.restart()
    } else leave.restart()
  }
  ParallelAnimation {
    id: enter
    NumberAnimation { target: root; property: "offset"; to: 0; duration: Style.duration(220); easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "alpha"; to: 1; duration: Style.duration(150); easing.type: Easing.OutCubic }
  }
  SequentialAnimation {
    id: leave
    PauseAnimation { duration: Style.duration(310) }
    ParallelAnimation {
      NumberAnimation { target: root; property: "offset"; to: root.travel; duration: Style.duration(230); easing.type: Easing.OutCubic }
      NumberAnimation { target: root; property: "alpha"; to: 0; duration: Style.duration(230); easing.type: Easing.OutCubic }
    }
  }
}
