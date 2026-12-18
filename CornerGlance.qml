import QtQuick
import QtQuick.Effects
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons

// The corner droplet's resting face, readable at a glance: "smart" shows
// the one thing that matters now, "dashboard" a few values side by side,
// "rings" Apple-Watch-style rings. Takes no input.
Item {
  id: root
  property var island
  property string look: "smart"

  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }
  readonly property real volume: sink?.audio ? (sink.audio.muted ? 0 : sink.audio.volume) : -1
  readonly property real battery: island && island.batteryLevel >= 0 ? island.batteryLevel / 100 : -1
  readonly property bool charging: !!island && island.charging
  readonly property real media: island && island.playing && island.length > 0 ? island.position / island.length : -1
  readonly property real focusFrac: island && island.timerActive && island.timerTotal > 0 ? island.timerRemaining / island.timerTotal : -1
  readonly property int unread: island ? island.unread : 0
  readonly property bool low: battery >= 0 && battery <= 0.2 && !charging
  readonly property color batteryColor: low ? Commons.Color.urgent : Commons.Color.accent
  readonly property bool animate: !!island && island.animate

  // What "smart" shows, most pressing first.
  readonly property string primary: media >= 0 && island.artUrl !== "" ? "media"
    : unread > 0 ? "alerts" : focusFrac >= 0 ? "focus" : battery >= 0 ? "battery" : "none"

  // Capsule: a small gauge (or three rings) on the left, a short label on the right.
  // One height for every face, so the capsule only changes width as it morphs.
  // The gauge sits concentric with the capsule's rounded end: the gap above
  // and below it equals the gap to its left.
  readonly property real capsuleHeight: Style.space(38)
  readonly property real gaugeSize: Style.space(28)
  readonly property real pad: (capsuleHeight - gaugeSize) / 2
  readonly property real endPad: Style.space(13)
  implicitWidth: look === "dashboard" ? chips.implicitWidth + 2 * endPad
    : pad + gaugeSize + (labelText.text !== "" ? Style.space(7) + labelText.implicitWidth : 0) + endPad
  implicitHeight: capsuleHeight
  width: implicitWidth
  height: implicitHeight

  // Keeps the position ticking while the progress ring is on screen.
  property bool counted: false
  readonly property bool wantsPosition: visible && opacity > 0 && look !== "dashboard" && media >= 0
  onWantsPositionChanged: if (island && counted !== wantsPosition) {
    counted = wantsPosition
    island.positionWanted += wantsPosition ? 1 : -1
  }
  Component.onDestruction: if (island && counted) island.positionWanted -= 1

  function fmt(seconds) {
    var m = Math.floor(seconds / 60)
    return m >= 1 ? m + "m" : seconds + "s"
  }

  function clock(seconds) {
    var s = Math.max(0, Math.floor(seconds || 0))
    return Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + (s % 60)
  }
  readonly property string smartLabel: shownPrimary === "media" ? "-" + clock((island.length || 0) - (island.position || 0))
    : shownPrimary === "alerts" ? String(Math.min(unread, 99))
    : shownPrimary === "focus" ? fmt(island.timerRemaining)
    : shownPrimary === "battery" ? Math.round(battery * 100) + "%" : ""
  readonly property string ringsLabel: unread > 0 ? String(Math.min(unread, 99))
    : battery >= 0 ? Math.round(battery * 100) + "%" : ""

  // ---- smart: an open circular gauge (Apple's accessory-circular shape): the
  // value on the ring and a glyph or the album art inside it, the value as a
  // label beside it. The content cross-fades when what matters changes.
  property string shownPrimary: "none"
  onPrimaryChanged: swap.restart()
  Component.onCompleted: {
    shownPrimary = primary
    // The change handler can miss the initial value (created mid-song).
    if (island && wantsPosition && !counted) { counted = true; island.positionWanted += 1 }
  }
  SequentialAnimation {
    id: swap
    NumberAnimation { target: smartFace; property: "opacity"; to: 0; duration: root.animate ? Style.duration(150) : 0; easing.type: Easing.InCubic }
    ScriptAction { script: root.shownPrimary = root.primary }
    NumberAnimation { target: smartFace; property: "opacity"; to: 1; duration: root.animate ? Style.duration(260) : 0; easing.type: Easing.OutCubic }
  }

  Item {
    id: capsule
    anchors.fill: parent
    visible: root.look !== "dashboard"
    Item {
      id: gauge
      x: root.pad
      anchors.verticalCenter: parent.verticalCenter
      width: root.gaugeSize; height: width
      // smart
      GlanceRing {
        anchors.fill: parent
        visible: root.look === "smart"
        animate: root.animate
        sweep: 270; startAngle: 135
        lineWidth: Style.space(3)
        fraction: root.shownPrimary === "media" ? root.media : root.shownPrimary === "focus" ? root.focusFrac
          : root.shownPrimary === "battery" ? root.battery : root.shownPrimary === "alerts" ? 1 : 0
        color: root.shownPrimary === "battery" ? root.batteryColor : Commons.Color.accent
      }
      Item {
        id: smartFace
        anchors.fill: parent
        visible: root.look === "smart"
        Item {
          id: art
          visible: root.shownPrimary === "media"
          anchors.centerIn: parent
          width: parent.width - Style.space(10); height: width
          Image {
            id: cover
            anchors.fill: parent
            source: root.shownPrimary === "media" ? root.island.artUrl : ""
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectCrop
            visible: false
            asynchronous: true
          }
          Item {
            id: artMask
            anchors.fill: parent
            layer.enabled: true
            visible: false
            Rectangle { anchors.fill: parent; radius: width / 2 }
          }
          MultiEffect { anchors.fill: parent; source: cover; maskEnabled: true; maskSource: artMask }
        }
        Text {
          visible: root.shownPrimary !== "media"
          anchors.centerIn: parent
          textFormat: Text.PlainText
          color: root.shownPrimary === "battery" ? root.batteryColor : Commons.Color.bar.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          text: root.shownPrimary === "alerts" ? "󰂚" : root.shownPrimary === "focus" ? "󰔛"
            : root.shownPrimary === "battery" ? (root.charging ? "󰂄" : "󰁹") : "\u2022"
        }
      }
      // rings: battery outside, timer (or track progress) in the middle, volume inside
      GlanceRing {
        anchors.fill: parent
        visible: root.look === "rings"
        animate: root.animate
        lineWidth: Style.space(3)
        fraction: Math.max(0, root.battery)
        color: root.batteryColor
      }
      GlanceRing {
        anchors.centerIn: parent
        visible: root.look === "rings"
        width: parent.width - Style.space(8); height: width
        animate: root.animate
        lineWidth: Style.space(3)
        fraction: root.focusFrac >= 0 ? root.focusFrac : Math.max(0, root.media)
        color: root.focusFrac >= 0 ? Commons.Color.warning : Commons.Color.accent
      }
      GlanceRing {
        anchors.centerIn: parent
        visible: root.look === "rings"
        width: parent.width - Style.space(16); height: width
        animate: root.animate
        lineWidth: Style.space(3)
        fraction: Math.max(0, root.volume)
        color: Commons.Color.bar.text
      }
    }
    Text {
      id: labelText
      x: root.pad + root.gaugeSize + Style.space(7)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      color: Commons.Color.bar.text
      font.family: Style.font.family
      font.bold: true
      font.pixelSize: Style.font.body
      text: root.look === "smart" ? root.smartLabel : root.ringsLabel
      opacity: root.look === "smart" ? smartFace.opacity : 1
    }
  }

  // ---- dashboard
  Row {
    id: chips
    visible: root.look === "dashboard"
    anchors.centerIn: parent
    spacing: Style.space(10)
    Repeater {
      model: [
        { glyph: "󰁹", value: root.battery >= 0 ? Math.round(root.battery * 100) + (root.charging ? "\u03df" : "") : "", hot: root.low },
        { glyph: "󰕾", value: root.volume >= 0 ? String(Math.round(root.volume * 100)) : "", hot: false },
        { glyph: "󰂚", value: root.unread > 0 ? String(root.unread) : "", hot: root.unread > 0 }
      ]
      Row {
        required property var modelData
        visible: modelData.value !== ""
        spacing: Style.space(3)
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: modelData.glyph
          color: modelData.hot ? (root.low ? Commons.Color.urgent : Commons.Color.accent) : Commons.Color.bar.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: modelData.value
          color: Commons.Color.bar.text
          font.family: Style.font.family
          font.bold: true
          font.pixelSize: Style.font.body
        }
      }
    }
  }
}
