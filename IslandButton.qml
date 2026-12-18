import QtQuick
import qs.Commons
import qs.Commons as Commons

// Round icon button. "filled" is the primary action (play), drawn as an
// accent disc; the rest are bare glyphs with a soft hover halo. "label"
// names it for screen readers; Tab reaches it, Space or Enter presses it.
Item {
  id: root

  property string glyph: ""
  property string label: ""
  // Off for buttons a parent control steps with its own keys.
  property bool tabbable: true
  property bool filled: false
  property bool accent: false
  property int size: Style.space(30)
  property int glyphSize: Style.font.iconLarge
  signal clicked()

  implicitWidth: size
  implicitHeight: size
  activeFocusOnTab: tabbable && visible && enabled
  Keys.onSpacePressed: root.clicked()
  Keys.onReturnPressed: root.clicked()
  Keys.onEnterPressed: root.clicked()
  Accessible.role: Accessible.Button
  Accessible.name: label
  Accessible.onPressAction: root.clicked()

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    color: root.filled ? Commons.Color.accent
      : Util.alpha(Commons.Color.bar.text, mouse.containsMouse ? 0.1 : 0)
    scale: mouse.pressed ? 0.96 : (mouse.containsMouse && root.filled ? 1.06 : 1)
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  }

  Glyph {
    id: icon
    anchors.centerIn: parent
    // A play triangle looks centered on its centroid, not its box.
    anchors.horizontalCenterOffset: root.glyph === "󰐊" ? Math.round(width * 0.1) : 0
    text: root.glyph
    color: root.filled ? Commons.Color.bar.background
      : (root.accent ? Commons.Color.accent : Commons.Color.bar.text)
    opacity: root.filled || mouse.containsMouse || root.activeFocus ? 1 : 0.75
    font.family: Style.font.family
    font.pixelSize: root.glyphSize
  }

  // Swapping icons (play to pause) pops the new one in.
  onGlyphChanged: pop.restart()
  NumberAnimation {
    id: pop
    target: icon
    property: "scale"
    from: 0.94
    to: 1
    duration: Style.duration(165)
    easing.type: Easing.Bezier
    easing.bezierCurve: Style.easeOut
  }

  IslandFocusRing { radius: width / 2 }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
