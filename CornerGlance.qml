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

  readonly property real face: Style.space(look === "rings" ? 42 : 46)
  implicitWidth: look === "dashboard" ? chips.implicitWidth + Style.space(18) : face
  implicitHeight: look === "dashboard" ? Style.space(30) : face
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

  // ---- smart: an open circular gauge (Apple's accessory-circular shape): the
  // value on the ring, a glyph in the middle and a short label in the gap.
  // The content cross-fades when what matters changes.
  property string shownPrimary: "none"
  onPrimaryChanged: swap.restart()
  Component.onCompleted: shownPrimary = primary
  SequentialAnimation {
    id: swap
    NumberAnimation { target: smartFace; property: "opacity"; to: 0; duration: root.animate ? Style.duration(150) : 0; easing.type: Easing.InCubic }
    ScriptAction { script: root.shownPrimary = root.primary }
    NumberAnimation { target: smartFace; property: "opacity"; to: 1; duration: root.animate ? Style.duration(260) : 0; easing.type: Easing.OutCubic }
  }
  Item {
    anchors.fill: parent
    visible: root.look === "smart"
    GlanceRing {
      anchors.fill: parent
      animate: root.animate
      sweep: 270; startAngle: 135
      lineWidth: Style.space(4)
      fraction: root.shownPrimary === "media" ? root.media : root.shownPrimary === "focus" ? root.focusFrac
        : root.shownPrimary === "battery" ? root.battery : root.shownPrimary === "alerts" ? 1 : 0
      color: root.shownPrimary === "battery" ? root.batteryColor : Commons.Color.accent
    }
    Item {
      id: smartFace
      anchors.fill: parent
      Item {
        id: art
        visible: root.shownPrimary === "media"
        anchors.centerIn: parent
        width: parent.width - Style.space(16); height: width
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
        id: glyph
        visible: root.shownPrimary !== "media"
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.5 - height * 0.62
        textFormat: Text.PlainText
        color: root.shownPrimary === "battery" ? root.batteryColor : Commons.Color.bar.text
        font.family: Style.font.family
        font.pixelSize: Style.font.title
        text: root.shownPrimary === "alerts" ? "󰂚" : root.shownPrimary === "focus" ? "󰔛"
          : root.shownPrimary === "battery" ? (root.charging ? "󰂄" : "󰁹") : ""
      }
      Text {
        visible: root.shownPrimary !== "media" && root.shownPrimary !== "none"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(1)
        textFormat: Text.PlainText
        color: Commons.Color.bar.text
        font.family: Style.font.family
        font.bold: true
        font.pixelSize: Style.font.bodySmall
        text: root.shownPrimary === "alerts" ? String(Math.min(root.unread, 99))
          : root.shownPrimary === "focus" ? root.fmt(root.island.timerRemaining)
          : Math.round(root.battery * 100) + "%"
      }
      Rectangle {
        visible: root.shownPrimary === "none"
        anchors.centerIn: parent
        width: Style.space(8); height: width; radius: width / 2
        color: Util.alpha(Commons.Color.bar.text, 0.6)
      }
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

  // ---- rings: battery outside, timer (or track progress) in the middle, volume inside
  Item {
    anchors.fill: parent
    visible: root.look === "rings"
    GlanceRing {
      anchors.fill: parent
      animate: root.animate
      lineWidth: Style.space(4)
      fraction: Math.max(0, root.battery)
      color: root.batteryColor
    }
    GlanceRing {
      anchors.centerIn: parent
      width: parent.width - Style.space(10); height: width
      animate: root.animate
      lineWidth: Style.space(4)
      fraction: root.focusFrac >= 0 ? root.focusFrac : Math.max(0, root.media)
      color: root.focusFrac >= 0 ? Commons.Color.warning : Commons.Color.accent
    }
    GlanceRing {
      anchors.centerIn: parent
      width: parent.width - Style.space(20); height: width
      animate: root.animate
      lineWidth: Style.space(4)
      fraction: Math.max(0, root.volume)
      color: Commons.Color.bar.text
    }
    Text {
      visible: root.unread > 0
      anchors.centerIn: parent
      textFormat: Text.PlainText
      color: Commons.Color.accent
      font.family: Style.font.family
      font.bold: true
      font.pixelSize: Style.font.bodySmall
      text: String(Math.min(root.unread, 9))
    }
  }
}
