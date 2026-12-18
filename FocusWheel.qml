pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "IslandModel.js" as IslandModel

Column {
  id: root
  required property var island
  required property int initialMinutes
  signal startRequested(int minutes)

  readonly property int minimum: 1
  readonly property int maximum: 120
  property real position: initialMinutes
  readonly property int draftMinutes: Math.round(position)
  property real wheelRemainder: 0
  spacing: Style.spacing.md

  function select(value) { position = Math.max(minimum, Math.min(maximum, value)) }
  function step(delta) { select(draftMinutes + delta) }
  onInitialMinutesChanged: select(initialMinutes)

  Item {
    id: ruler
    objectName: "focusDurationRuler"
    width: parent.width
    height: Style.space(72)
    clip: true
    activeFocusOnTab: true
    readonly property real pitch: Style.space(12)
    readonly property real midpoint: width / 2
    Accessible.role: Accessible.Slider
    Accessible.name: root.island.tr("set_focusMinutes")
    Accessible.description: root.island.tr("minutes", root.draftMinutes)
    Accessible.onIncreaseAction: root.step(1)
    Accessible.onDecreaseAction: root.step(-1)

    Keys.onLeftPressed: root.step(-1)
    Keys.onRightPressed: root.step(1)
    Keys.onUpPressed: root.step(1)
    Keys.onDownPressed: root.step(-1)
    Keys.onPressed: event => {
      switch (event.key) {
      case Qt.Key_PageUp: root.step(10); break
      case Qt.Key_PageDown: root.step(-10); break
      case Qt.Key_Home: root.select(root.minimum); break
      case Qt.Key_End: root.select(root.maximum); break
      default: return
      }
      event.accepted = true
    }
    Keys.onReturnPressed: root.startRequested(root.draftMinutes)
    Keys.onEnterPressed: root.startRequested(root.draftMinutes)

    Repeater {
      model: root.maximum - root.minimum + 1
      Item {
        required property int index
        readonly property int minute: root.minimum + index
        readonly property bool major: minute % 5 === 0
        readonly property real offset: ruler.pitch * (minute - root.position)
        x: ruler.midpoint + offset - width / 2
        width: ruler.pitch
        height: ruler.height
        visible: Math.abs(offset) <= ruler.midpoint + width
        opacity: Math.max(0, Math.min(1, (ruler.midpoint - Math.abs(offset)) / Style.space(32)))
          * (minute <= root.draftMinutes ? 1 : 0.34)
        Text {
          visible: parent.major
          anchors.horizontalCenter: parent.horizontalCenter
          y: Style.space(2)
          text: parent.minute
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          y: Style.space(23)
          width: Style.space(parent.minute === root.draftMinutes ? 4 : 3)
          height: Style.space(parent.major ? 31 : 24)
          radius: width / 2
          color: Commons.Color.accent
        }
      }
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      y: Style.space(54)
      text: "▲"
      color: Commons.Color.accent
      font.pixelSize: Style.space(13)
    }
    IslandFocusRing { radius: Style.space(10) }

    MouseArea {
      anchors.fill: parent
      cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
      preventStealing: true
      property real pressedX: 0
      property real startPosition: 0
      property bool dragging: false
      onPressed: event => {
        ruler.forceActiveFocus()
        pressedX = event.x
        startPosition = root.position
        dragging = false
      }
      onPositionChanged: event => {
        if (!pressed) return
        const delta = event.x - pressedX
        if (Math.abs(delta) > Style.space(4)) dragging = true
        if (dragging) root.select(startPosition - delta / ruler.pitch)
      }
      onReleased: event => root.select(Math.round(dragging ? root.position
        : startPosition + (event.x - ruler.midpoint) / ruler.pitch))
      onCanceled: root.select(root.draftMinutes)
      onWheel: event => {
        const pixel = event.pixelDelta.x || event.pixelDelta.y
        const angle = event.angleDelta.x || event.angleDelta.y
        if (!pixel && !angle) { event.accepted = false; return }
        root.wheelRemainder += pixel ? pixel / ruler.pitch : angle / 120
        const count = Math.trunc(root.wheelRemainder)
        if (count) {
          root.step(count)
          root.wheelRemainder -= count
        }
        event.accepted = true
      }
    }
  }

  Item {
    width: parent.width
    height: Math.max(start.implicitHeight, readout.implicitHeight)
    IslandPill {
      id: start
      objectName: "focusStartButton"
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      label: root.island.tr("startTimer")
      on: true
      onClicked: root.startRequested(root.draftMinutes)
    }
    Text {
      id: readout
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: IslandModel.clock(root.draftMinutes * 60)
      color: Commons.Color.accent
      font.family: Style.font.family
      font.pixelSize: Style.space(33)
      font.features: { "tnum": 1 }
    }
  }
}
