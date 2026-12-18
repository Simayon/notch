import QtQuick
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: root
  property bool upright: false
  property bool compact: false
  property bool inside: false
  property bool charging: false
  property int level: 0
  property string valueText: String(level)
  property color ink: Commons.Color.bar.text
  readonly property real charge: Math.max(0, Math.min(level, 100)) / 100
  readonly property real inset: Style.space(2)
  implicitWidth: Style.space(upright ? (inside ? (compact ? 15 : 17) : 12)
    : (inside ? (compact ? 23 : 34) : compact ? 17 : 23))
  implicitHeight: Style.space(upright ? (inside ? (compact ? 20 : 27) : compact ? 17 : 21)
    : (inside ? (compact ? 13 : 16) : 12))
  radius: Style.space(inside ? 4 : 3)
  color: "transparent"
  border.color: ink
  Rectangle {
    objectName: "batteryTerminal"
    x: root.upright ? (parent.width - width) / 2 : parent.width
    y: root.upright ? -height : (parent.height - height) / 2
    width: Style.space(root.upright ? 6 : 2)
    height: Style.space(root.upright ? 2 : 5)
    radius: Style.space(1)
    color: root.ink
  }
  Rectangle {
    objectName: "batteryFill"
    x: root.inset
    y: root.upright ? parent.height - root.inset - height : root.inset
    width: (parent.width - 2 * root.inset) * (root.upright ? 1 : root.charge)
    height: (parent.height - 2 * root.inset) * (root.upright ? root.charge : 1)
    radius: Style.space(1)
    opacity: root.inside ? 0.38 : 1
    color: root.charging ? Commons.Color.accent : root.level <= 20 ? Commons.Color.urgent : root.ink
  }
  Text {
    anchors.centerIn: parent
    visible: root.inside
    textFormat: Text.PlainText
    text: root.valueText
    color: root.ink
    font.family: Style.font.family
    font.bold: true
    font.pixelSize: Style.space(root.upright ? (root.compact ? 7 : 8) : (root.compact ? 9 : 10))
  }
  Text {
    anchors.centerIn: parent
    visible: root.charging && !root.inside
    text: "ϟ"
    font.bold: true
    font.pixelSize: Style.space(root.compact ? 11 : 14)
    color: Commons.Color.bar.background
    style: Text.Outline
    styleColor: Commons.Color.accent
  }
}
