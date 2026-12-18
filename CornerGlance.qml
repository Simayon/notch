import QtQuick
import QtQuick.Effects
import Quickshell.Bluetooth
import Quickshell.Networking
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

  // Wi-Fi and Bluetooth, for the rings face.
  readonly property var wifiDevice: (Networking.devices?.values ?? []).find(d => d.type === DeviceType.Wifi) ?? null
  readonly property bool wifiOn: Networking.wifiEnabled && !!wifiDevice?.connected
  readonly property real wifiSignal: (wifiDevice?.networks?.values ?? []).find(n => n.connected)?.signalStrength ?? 1
  readonly property string wifiGlyph: !Networking.wifiEnabled ? "󰤮" : !wifiDevice?.connected ? "󰤯"
    : wifiSignal < 0.25 ? "󰤟" : wifiSignal < 0.45 ? "󰤢" : wifiSignal < 0.6 ? "󰤥" : "󰤨"
  readonly property bool bluetoothConnected: (Bluetooth.devices?.values ?? []).some(d => d.connected)
  readonly property color bluetoothBlue: "#4a90ff"

  // Customisation (Corner settings).
  readonly property var cfg: island ? island.cfg : ({})
  readonly property real scale: cfg.cornerSize === "small" ? 0.88 : cfg.cornerSize === "large" ? 1.15 : 1
  function px(v) { return Style.space(v) * scale }
  function fs(v) { return Math.round(v * scale) }
  readonly property bool showLabel: cfg.cornerLabel !== false
  // The rings, outermost first.
  readonly property var ringKinds: {
    var k = []
    if (cfg.ringBattery !== false) k.push("battery")
    if (cfg.ringActivity !== false) k.push("activity")
    if (cfg.ringVolume !== false) k.push("volume")
    if (cfg.ringBluetooth !== false) k.push("bluetooth")
    return k
  }
  readonly property bool wifiCentre: cfg.ringWifi !== false
  function ringValue(kind) {
    return kind === "battery" ? Math.max(0, battery) : kind === "volume" ? Math.max(0, volume)
      : kind === "bluetooth" ? (bluetoothConnected ? 1 : 0) : (focusFrac >= 0 ? focusFrac : Math.max(0, media))
  }
  function ringColor(kind) {
    return kind === "battery" ? batteryColor : kind === "volume" ? Commons.Color.bar.text
      : kind === "bluetooth" ? bluetoothBlue : (focusFrac >= 0 ? Commons.Color.warning : Commons.Color.accent)
  }

  // What "smart" shows, most pressing first.
  readonly property string primary: media >= 0 && island.artUrl !== "" ? "media"
    : unread > 0 ? "alerts" : focusFrac >= 0 ? "focus" : battery >= 0 ? "battery" : "none"

  // Capsule: a small gauge (or three rings) on the left, a short label on the right.
  // One height for every face, so the capsule only changes width as it morphs.
  // The gauge sits concentric with the capsule's rounded end: the gap above
  // and below it equals the gap to its left.
  readonly property bool rings: look === "rings"
  // Rings carry four arcs and a Wi-Fi glyph, so they get a taller capsule.
  // Whole, even pixels, so the gauge stays centred in the capsule at any size.
  readonly property real capsuleHeight: 2 * Math.round(px(rings ? 46 : 38) / 2)
  readonly property real gaugeSize: 2 * Math.round(px(rings ? 38 : 28) / 2)
  readonly property real pad: (capsuleHeight - gaugeSize) / 2
  readonly property real endPad: labelText.text !== "" ? px(13) : pad
  implicitWidth: look === "dashboard" ? chips.implicitWidth + 2 * px(13)
    : pad + gaugeSize + (labelText.text !== "" ? px(7) + labelText.implicitWidth : 0) + endPad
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
  readonly property string smartLabel: !showLabel ? "" : shownPrimary === "media" ? "-" + clock((island.length || 0) - (island.position || 0))
    : shownPrimary === "alerts" ? String(Math.min(unread, 99))
    : shownPrimary === "focus" ? fmt(island.timerRemaining)
    : shownPrimary === "battery" ? Math.round(battery * 100) + "%" : ""
  // Rings: no battery text (the outer ring is the battery); opt-in count or timer.
  readonly property string ringsLabel: cfg.ringLabel !== true ? "" : unread > 0 ? String(Math.min(unread, 99))
    : focusFrac >= 0 ? fmt(island.timerRemaining) : ""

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
        lineWidth: root.px(3)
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
          width: parent.width - root.px(10); height: width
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
          font.pixelSize: root.fs(Style.font.body)
          text: root.shownPrimary === "alerts" ? "󰂚" : root.shownPrimary === "focus" ? "󰔛"
            : root.shownPrimary === "battery" ? (root.charging ? "󰂄" : "󰁹") : "\u2022"
        }
      }
      // rings: battery outside, timer (or track progress), volume, and a blue
      // half ring for Bluetooth inside, with the Wi-Fi signal in the middle.
      Repeater {
        id: ringRepeater
        model: root.rings ? root.ringKinds : []
        GlanceRing {
          required property string modelData
          required property int index
          readonly property real hole: root.wifiCentre ? root.px(13) : root.px(3)
          readonly property real stepR: Math.min(root.px(4), (root.gaugeSize / 2 - hole / 2) / Math.max(1, root.ringKinds.length))
          anchors.centerIn: parent
          width: root.gaugeSize - 2 * stepR * index
          height: width
          animate: root.animate
          lineWidth: Math.max(root.px(1.6), Math.min(root.px(3), stepR - root.px(1.1)))
          sweep: modelData === "bluetooth" ? 180 : 360
          startAngle: modelData === "bluetooth" ? 180 : -90
          fraction: root.ringValue(modelData)
          color: root.ringColor(modelData)
        }
      }
      Text {
        visible: root.rings && root.wifiCentre
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.wifiGlyph
        color: root.wifiOn ? Commons.Color.bar.text : Util.alpha(Commons.Color.bar.text, 0.45)
        font.family: Style.font.family
        font.pixelSize: Math.round(root.px(13))
      }
    }
    Text {
      id: labelText
      x: root.pad + root.gaugeSize + root.px(7)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      color: Commons.Color.bar.text
      font.family: Style.font.family
      font.bold: true
      font.pixelSize: root.fs(Style.font.body)
      text: root.look === "smart" ? root.smartLabel : root.ringsLabel
      opacity: root.look === "smart" ? smartFace.opacity : 1
    }
  }

  // ---- dashboard
  Row {
    id: chips
    visible: root.look === "dashboard"
    anchors.centerIn: parent
    spacing: root.px(10)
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
          font.pixelSize: root.fs(Style.font.body)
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
