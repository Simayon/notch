pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons

Grid {
  id: strip
  required property var island
  required property bool resting
  readonly property var cfg: island.cfg
  readonly property var configuredOrder: cfg.statusOrder.slice(0, 256).split(/\s+/).filter((s, i, a) =>
    /^(wifi|speed|bluetooth|clock|alerts|volume|caps|battery)$/.test(s) && a.indexOf(s) === i)
  // In the corner droplet the battery comes second to last and the
  // notifications last, whatever the configured order.
  readonly property var order: !droplet ? configuredOrder
    : configuredOrder.filter(s => s !== "battery" && s !== "alerts")
      .concat(configuredOrder.includes("battery") ? ["battery"] : [], configuredOrder.includes("alerts") ? ["alerts"] : [])
  readonly property color ink: cfg.statusSurface === "black" ? "white" : Commons.Color.bar.text
  readonly property var devices: Networking.devices?.values ?? []
  readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi && d.connected)
    ?? devices.find(d => d.type === DeviceType.Wifi) ?? null
  readonly property bool joining: Networking.wifiEnabled && !wifi?.connected
    && (wifi?.networks?.values ?? []).some(n => n.stateChanging)
  readonly property var connectedNetwork: (wifi?.networks?.values ?? []).find(n => n.connected)
  readonly property bool bluetoothConnected: (Bluetooth.devices?.values ?? []).some(d => d.connected)
  readonly property var sink: order.includes("volume") ? Pipewire.defaultAudioSink : null
  readonly property var battery: UPower.displayDevice
  readonly property int level: battery?.isPresent ? Math.round(100 * battery.percentage) : -1
  readonly property bool charging: battery?.state === UPowerDeviceState.Charging
  readonly property bool motion: island.animate && cfg.motionStyle !== "minimal" && resting && Style.duration(250) > 0
  // Each slot owns half its gap so a radio can enter without a spacing jump
  // (no Grid spacing; the open droplet sets its own below).
  // Stacked top to bottom (the corner drop-down list) instead of in a row.
  property bool vertical: false
  // In the corner droplet a click opens the notifications, wherever it lands.
  property bool droplet: false
  columns: vertical ? 1 : Math.max(1, order.length)
  horizontalItemAlignment: Grid.AlignHCenter
  verticalItemAlignment: Grid.AlignVCenter
  // A stacked list gets even gaps and one icon cell, so the rows line up.
  // In the open droplet every icon sits in its own equal cell, evenly spaced.
  rowSpacing: vertical ? Style.space(8) : 0
  columnSpacing: droplet && !vertical ? Style.space(6) : 0
  readonly property real cell: Style.space(24)

  required property bool nearby
  signal chosen()
  PwObjectTracker { objects: strip.sink ? [strip.sink] : [] }
  SystemClock { id: clock; precision: SystemClock.Minutes }

  // Sample only the selected link. Never compare counters across devices or suspend.
  readonly property string link: (wifi?.connected ? wifi : devices.find(d => d.type === DeviceType.Wired && d.connected))?.name ?? ""
  property real lastBytes: 0
  property real lastTime: 0
  property real rate: 0
  function resetRate() { rate = 0; lastTime = 0 }
  onLinkChanged: resetRate()
  FileView {
    id: counters
    path: "/proc/net/dev"
    printErrors: false
    preload: true
    blockLoading: false
    onLoaded: {
      const line = text().split("\n").find(s => s.trim().startsWith(strip.link + ":"))
      if (!line) return strip.resetRate()
      const bytes = Number(line.slice(line.lastIndexOf(":") + 1).trim().split(/\s+/)[0])
      const now = Date.now()
      const dt = now - strip.lastTime
      strip.rate = dt > 0 && dt < 6000 && bytes >= strip.lastBytes ? 1000 * (bytes - strip.lastBytes) / dt : 0
      strip.lastTime = now
      strip.lastBytes = bytes
    }
    onLoadFailed: strip.resetRate()
  }
  Timer {
    running: strip.resting && strip.link !== "" && strip.order.includes("speed")
    interval: 1500
    triggeredOnStart: true
    repeat: true
    onTriggered: counters.reload()
    onRunningChanged: if (!running) strip.resetRate()
  }

  // The kernel exposes one LED per keyboard. No privileged input access.
  FolderListModel {
    id: leds
    folder: "file:///sys/class/leds"
    nameFilters: ["*::capslock"]
    showFiles: false
    showDirs: true
  }
  FileView {
    id: caps
    path: leds.count && strip.order.includes("caps") ? leds.get(0, "filePath") + "/brightness" : ""
    printErrors: false
    preload: true
    blockLoading: false
    property bool lit: false
    onLoaded: lit = text().trim() === "1"
    onLoadFailed: lit = false
  }
  Timer {
    running: strip.resting && caps.path !== ""
    interval: 750
    repeat: true
    triggeredOnStart: true
    onTriggered: caps.reload()
  }

  function label(key) {
    switch (key) {
    case "wifi":
      if (!Networking.wifiEnabled) return "󰤮"
      if (!wifi?.connected) return joining ? "󰤥" : "󰤯"
      const signalLevel = connectedNetwork?.signalStrength ?? 1
      return signalLevel < 0.25 ? "󰤟" : signalLevel < 0.45 ? "󰤢" : signalLevel < 0.6 ? "󰤥" : "󰤨"
    case "speed":
      if (!link || cfg.statusSpeed === "off" || (cfg.statusSpeed === "hover" && !nearby) || (cfg.statusSpeed === "transfer" && rate < 1024)) return ""
      return "↓" + (rate >= 1048576 ? Commons.I18n.formatNumber(rate / 1048576, 1) + " MiB/s"
        : Commons.I18n.formatNumber(Math.round(rate / 1024)) + " KiB/s")
    case "bluetooth": return bluetoothConnected ? "󰂱" : Bluetooth.defaultAdapter?.enabled ? "󰂯" : ""
    case "clock": return Qt.locale(Commons.I18n.formatLocale).toString(clock.date, island.hour24 ? "HH:mm" : "h:mm AP")
    case "alerts": {
      if (!island.notificationsLive) return ""
      const bell = island.doNotDisturb ? "󰂛" : "󰂚"
      return island.unread && cfg.statusAlerts === "bell" ? bell + " " + Commons.I18n.formatNumber(island.unread) : bell
    }
    case "volume": return !sink?.audio ? "" : sink.audio.muted ? "󰝟" : sink.audio.volume < 0.5 ? "󰖀" : "󰕾"
    case "caps": return caps.lit ? "⇪" : ""
    case "battery": return level < 0 ? "" : Commons.I18n.formatNumber(level) + "%"
    }
    return ""
  }

  Repeater {
    model: strip.order
    delegate: Item {
      id: wrap
      required property string modelData
      width: strip.droplet ? Math.max(slot.width, strip.cell) : slot.width
      height: strip.droplet ? Math.max(slot.height, strip.cell) : slot.height
      visible: slot.reveal > 0
      // Hovering an icon lights it, so it reads as clickable.
      HoverHandler { id: slotHover; cursorShape: Qt.PointingHandCursor }
      Rectangle {
        anchors.fill: parent
        anchors.margins: -Style.space(4)
        radius: Style.space(9)
        color: Util.alpha(strip.ink, 0.18)
        opacity: slotHover.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(110) } }
      }
      Row {
      id: slot
      anchors.centerIn: parent
      readonly property string modelData: wrap.modelData
      readonly property bool radio: modelData === "bluetooth"
      readonly property bool variable: radio || modelData === "speed" || modelData === "caps"
      readonly property string value: strip.label(modelData)
      readonly property bool present: value !== ""
      // The unread count as a number in a circle, and the battery level inside its outline.
      readonly property bool badge: modelData === "alerts" && strip.cfg.statusAlerts !== "bell" && strip.island.unread > 0
      readonly property bool inside: modelData === "battery" && strip.cfg.statusBattery !== "beside"
      // A toggle made from the expanded controls should animate on return.
      property bool deferred: false
      onPresentChanged: deferred = radio && present && !strip.resting
      Connections {
        target: strip
        function onRestingChanged() {
          if (strip.resting && slot.deferred) Qt.callLater(() => { slot.deferred = false })
        }
      }
      property real reveal: present && !deferred ? 1 : 0
      Behavior on reveal {
        enabled: slot.variable && strip.motion
        NumberAnimation {
          duration: Style.duration(slot.present ? 195 : 125)
          easing.type: Easing.Bezier
          easing.bezierCurve: slot.present ? [0.22, 0.72, 0.24, 1, 1, 1] : [0.25, 0.65, 0.32, 1, 1, 1]
        }
      }
      spacing: Style.space(4)
      leftPadding: Style.space(4) * reveal
      rightPadding: Style.space(5) * reveal
      visible: reveal > 0
      // Retain the glyph until the closing motion has finished.
      property string lastGlyph: ""
      onValueChanged: if (variable && present) lastGlyph = value
      TapHandler {
        gesturePolicy: TapHandler.WithinBounds
        onTapped: {
          strip.chosen()
          if (strip.droplet && strip.cfg.cornerClick !== "panel") {
            strip.island.openAnchor = "corner"
            strip.island.openOn("notifications")
            return
          }
          const key = slot.modelData
          const panel = ({ wifi: "network", speed: "network", bluetooth: "bluetooth", volume: "audio", battery: "power" })[key]
          if (panel && strip.island.isOnBar("omarchy." + panel))
            Quickshell.execDetached(["omarchy-shell", "shell", "summon", "omarchy." + panel])
          else if (panel === "network") Quickshell.execDetached(["omarchy-menu", "network"])
          else if (key === "clock") strip.island.clockClicked()
          else {
            // From the corner pill the list opens at the side, not from the clock.
            if (strip.cfg.cornerMode) strip.island.openAnchor = "corner"
            strip.island.openOn(key === "alerts" ? "notifications" : "home")
          }
        }
      }
      Text {
        id: labelText
        textFormat: Text.PlainText
        text: slot.variable && !slot.present ? slot.lastGlyph : slot.value
        visible: !slot.badge && !slot.inside
        anchors.verticalCenter: parent.verticalCenter
        // In a list every icon gets the same cell width.
        width: (strip.vertical && !slot.inside ? Math.max(implicitWidth, strip.cell) : implicitWidth) * slot.reveal
        clip: !slot.radio && slot.reveal < 1
        font.features: { "tnum": 1 }
        horizontalAlignment: Text.AlignHCenter
        opacity: slot.reveal
        transform: Scale {
          origin.x: labelText.width / 2
          origin.y: labelText.height / 2
          // Squeeze horizontally, then settle as the neighbours separate.
          xScale: slot.radio ? 0.50 + 0.50 * slot.reveal : 1
          yScale: slot.radio ? 1 + 0.08 * Math.sin(Math.PI * slot.reveal) : 1
        }
        color: slot.modelData === "alerts" && strip.island.doNotDisturb
          ? (strip.cfg.statusSurface === "black" ? Commons.Color.warning : Commons.Color.accent) : strip.ink
        font.family: Style.font.family
        // The speaker glyph draws small for its size.
        font.pixelSize: slot.modelData === "volume" ? Style.font.heading : Style.font.body
      }
      Rectangle {
        id: badgeCircle
        visible: slot.badge
        anchors.verticalCenter: parent.verticalCenter
        width: strip.vertical ? strip.cell : Style.space(18)
        height: width
        radius: width / 2
        color: strip.island.doNotDisturb ? Commons.Color.warning : Commons.Color.accent
        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: strip.island.unread > 99 ? "99+" : String(strip.island.unread)
          color: Commons.Color.bar.background
          font.family: Style.font.family
          font.bold: true
          font.pixelSize: strip.island.unread > 9 ? Style.space(9) : Style.space(11)
        }
      }
      Rectangle {
        id: cell
        visible: slot.modelData === "battery"
        anchors.verticalCenter: parent.verticalCenter
        width: slot.inside ? Style.space(34) : Style.space(23)
        height: slot.inside ? Style.space(16) : Style.space(12)
        radius: slot.inside ? Style.space(4) : Style.space(3)
        color: "transparent"
        border.color: strip.ink
        Rectangle {
          anchors.left: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(2); height: Style.space(5); radius: 1
          color: strip.ink
        }
        Rectangle {
          x: 2; y: 2
          height: parent.height - 4
          width: Math.max(0, (parent.width - 4) * strip.level / 100)
          radius: 1
          opacity: slot.inside ? 0.38 : 1
          color: strip.charging ? Commons.Color.accent : strip.level <= 20 ? Commons.Color.urgent : strip.ink
        }
        Text {
          anchors.centerIn: parent
          visible: slot.inside
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(strip.level)
          color: strip.ink
          font.family: Style.font.family
          font.bold: true
          font.pixelSize: Style.space(10)
        }
        Text {
          anchors.centerIn: parent
          visible: strip.charging && !slot.inside
          text: "ϟ"
          font.bold: true
          font.pixelSize: Style.space(14)
          color: Commons.Color.bar.background
          style: Text.Outline
          styleColor: Commons.Color.accent
        }
      }
      SequentialAnimation on opacity {
        running: strip.motion && ((slot.modelData === "wifi" && strip.joining)
          || (slot.modelData === "battery" && strip.charging))
        loops: Animation.Infinite
        NumberAnimation { to: 0.52; duration: Style.duration(280); easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: Style.duration(280); easing.type: Easing.InOutSine }
        onRunningChanged: if (!running) slot.opacity = 1
      }
    }
    }
  }
}
