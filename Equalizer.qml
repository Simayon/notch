import QtQuick
import qs.Commons
import qs.Commons as Commons

// Three bouncing bars while something plays; they settle flat when paused.
Row {
  id: root

  property bool playing: false
  property bool animate: true
  property int barHeight: Style.space(12)
  readonly property bool animated: animate && Style.duration(1) > 0

  spacing: Style.space(2)
  height: barHeight

  Repeater {
    model: [0.55, 1.0, 0.75]
    Rectangle {
      required property real modelData
      required property int index
      anchors.bottom: parent.bottom
      width: Style.space(3)
      radius: width / 2
      color: Commons.Color.accent
      readonly property real quietHeight: root.barHeight * 0.25
      property real motionHeight: quietHeight
      height: root.animated ? motionHeight : root.playing ? root.barHeight * modelData : quietHeight

      SequentialAnimation on motionHeight {
        running: root.visible && root.playing && root.animated
        loops: Animation.Infinite
        alwaysRunToEnd: root.visible && root.animated
        NumberAnimation { to: root.barHeight * modelData; duration: Style.duration(260 + index * 70); easing.type: Easing.InOutSine }
        NumberAnimation { to: quietHeight; duration: Style.duration(300 + index * 50); easing.type: Easing.InOutSine }
      }
    }
  }
}
