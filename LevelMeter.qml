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
    // Paint the fill inside the same full-size silhouette as the track. A
    // tiny fill is a slice of that silhouette, not a separate rounded pill.
    Rectangle {
      id: fill
      anchors.fill: parent
      radius: parent.radius
      readonly property color tint: Util.alpha(Commons.Color.accent, root.pressed ? 0.57 : 0.43)
      property real fraction: root.position
      readonly property bool reverse: root.upright || root.mirrored
      readonly property real boundary: reverse ? 1 - fraction : fraction
      readonly property real pixel: 1 / Math.max(1, root.upright ? height : width)
      objectName: "levelMeterFill"
      visible: fraction > 0
      Behavior on fraction {
        enabled: root.animate && !root.pressed
        NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic }
      }
      gradient: Gradient {
        orientation: root.upright ? Gradient.Vertical : Gradient.Horizontal
        GradientStop { position: 0; color: fill.reverse && fill.fraction < 1 ? "transparent" : fill.tint }
        GradientStop { position: fill.reverse ? Math.max(0, fill.boundary - fill.pixel) : fill.boundary
          color: fill.reverse && fill.fraction < 1 ? "transparent" : fill.tint }
        GradientStop { position: fill.reverse ? fill.boundary : Math.min(1, fill.boundary + fill.pixel)
          color: fill.reverse || fill.fraction >= 1 ? fill.tint : "transparent" }
        GradientStop { position: 1; color: fill.reverse || fill.fraction >= 1 ? fill.tint : "transparent" }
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
