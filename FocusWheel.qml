pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons

// An idle-only duration picker. The saved value is inserted into the list if
// it predates the five-minute wheel steps, so opening setup never edits it.
Column {
  id: root
  required property var island
  required property int initialMinutes
  signal startRequested(int minutes)

  property int draftMinutes: initialMinutes
  property var values: buildValues(initialMinutes)
  property real wheelRemainder: 0

  function buildValues(saved) {
    var out = []
    for (let n = 5; n <= 120; n += 5) out.push(n)
    if (saved >= 5 && saved <= 120 && out.indexOf(saved) < 0) {
      out.push(saved)
      out.sort(function(a, b) { return a - b })
    }
    return out
  }
  function indexFor(value) {
    var at = values.indexOf(value)
    return at >= 0 ? at : Math.max(0, Math.min(values.length - 1, Math.round((value - 5) / 5)))
  }
  function step(direction) {
    wheel.currentIndex = Math.max(0, Math.min(values.length - 1, wheel.currentIndex + direction))
    wheel.positionViewAtIndex(wheel.currentIndex, ListView.Center)
  }

  spacing: Style.spacing.sm
  Accessible.role: Accessible.SpinBox
  Accessible.name: island.tr("set_focusMinutes")
  Accessible.description: island.tr("minutes", draftMinutes)

  ListView {
    id: wheel
    width: parent.width
    height: Style.space(132)
    clip: true
    focus: true
    activeFocusOnTab: true
    model: root.values
    currentIndex: -1
    orientation: ListView.Vertical
    snapMode: ListView.SnapToItem
    highlightRangeMode: ListView.StrictlyEnforceRange
    preferredHighlightBegin: Math.round((height - delegateHeight) / 2)
    preferredHighlightEnd: preferredHighlightBegin + delegateHeight
    readonly property int delegateHeight: Style.space(40)
    highlightMoveDuration: root.island.animate ? Style.duration(145) : 0
    Accessible.ignored: true

    Component.onCompleted: {
      currentIndex = root.indexFor(root.initialMinutes)
      positionViewAtIndex(currentIndex, ListView.Center)
      root.draftMinutes = root.values[currentIndex]
    }
    onCurrentIndexChanged: {
      if (currentIndex < 0 || currentIndex >= root.values.length) return
      root.draftMinutes = root.values[currentIndex]
    }
    Keys.onUpPressed: root.step(1)
    Keys.onDownPressed: root.step(-1)
    Keys.onReturnPressed: root.startRequested(root.draftMinutes)
    Keys.onEnterPressed: root.startRequested(root.draftMinutes)

    WheelHandler {
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      onWheel: (event) => {
        const pixels = event.pixelDelta.y
        const amount = pixels !== 0 ? pixels : event.angleDelta.y / 120 * 40
        root.wheelRemainder += amount
        while (root.wheelRemainder >= 40) {
          root.step(1)
          root.wheelRemainder -= 40
        }
        while (root.wheelRemainder <= -40) {
          root.step(-1)
          root.wheelRemainder += 40
        }
        event.accepted = true
      }
    }

    delegate: Item {
      required property int index
      required property int modelData
      width: wheel.width
      height: wheel.delegateHeight
      readonly property bool selected: index === wheel.currentIndex
      opacity: selected ? 1 : 0.38
      Behavior on opacity {
        enabled: root.island.animate
        NumberAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic }
      }

      Rectangle {
        anchors.fill: parent
        radius: Style.space(10)
        color: Util.alpha(Commons.Color.accent, 0.1)
        border.width: parent.selected && wheel.activeFocus ? 1 : 0
        border.color: Commons.Color.accent
      }
      Text {
        anchors.centerIn: parent
        text: root.island.tr("minutes", modelData)
        color: Commons.Color.bar.text
        font.family: Style.font.family
        font.pixelSize: parent.selected ? Style.font.display : Style.font.body
        font.bold: parent.selected
      }
      TapHandler {
        onTapped: {
          wheel.forceActiveFocus()
          wheel.currentIndex = parent.index
        }
      }
    }
  }

  IslandPill {
    anchors.horizontalCenter: parent.horizontalCenter
    glyph: "󰐊"
    label: root.island.tr("a11y_play")
    on: true
    onClicked: root.startRequested(root.draftMinutes)
  }
}
