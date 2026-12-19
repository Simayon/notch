import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.Commons
import qs.Commons as Commons

Controls.Slider {
  id: root
  required property string label
  required property string glyph
  required property int deviceValue
  property bool animate: true
  readonly property bool upright: orientation === Qt.Vertical
  signal adjust(int percent)

  from: 0
  to: 100
  stepSize: 1
  leftPadding: 0; rightPadding: 0; topPadding: 0; bottomPadding: 0
  live: true
  wheelEnabled: true
  implicitHeight: Style.space(34)
  enabled: deviceValue >= 0
  activeFocusOnTab: enabled
  Accessible.name: label
  value: Math.max(0, Math.min(100, deviceValue))

  onMoved: {
    adjust(Math.round(value))
    reconcile.restart()
  }
  // Keep the thumb with the gesture while the device acknowledges the write.
  onDeviceValueChanged: if (!pressed && !reconcile.running) value = Math.max(0, Math.min(100, deviceValue))
  onPressedChanged: if (!pressed) reconcile.restart()
  Timer {
    id: reconcile
    interval: 420
    onTriggered: if (!root.pressed) root.value = Math.max(0, Math.min(100, root.deviceValue))
  }

  background: Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: Util.alpha(Commons.Color.bar.text, 0.09)
    border.width: root.activeFocus ? 1 : 0
    border.color: Commons.Color.accent
    clip: true
    Rectangle {
      anchors.bottom: parent.bottom
      anchors.left: root.mirrored && !root.upright ? undefined : parent.left
      anchors.right: root.mirrored && !root.upright ? parent.right : undefined
      width: root.upright ? parent.width : parent.width * root.position
      height: root.upright ? parent.height * root.position : parent.height
      radius: height / 2
      color: Util.alpha(Commons.Color.accent, root.pressed ? 0.57 : 0.43)
      Behavior on height {
        enabled: root.upright && root.animate && !root.pressed
        NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic }
      }
      Behavior on width {
        enabled: root.animate && !root.pressed
        NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic }
      }
    }
    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      horizontalAlignment: Text.AlignHCenter
      text: root.glyph + (root.upright ? "\n" : "  ") + (root.enabled ? Math.round(root.value) + "%" : "—")
      color: Commons.Color.bar.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.bold: true
    }
  }
  handle: Item { implicitWidth: 0; implicitHeight: 0 }
}
