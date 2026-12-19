import QtQuick
import qs.Commons
import qs.Commons as Commons
import "IslandModel.js" as IslandModel
import "AgentModel.js" as AgentModel
import "MediaModel.js" as MediaModel

// The glance: one line saying what just changed. Media and the timer show
// their track or countdown; Omarchy's OSD and the battery show an icon with
// a message or a level bar.
Row {
  id: root

  required property var island
  property string screenName: ""
  property real availableWidth: Style.space(380)

  // A closing view keeps its own presentation for the fade only. It can't
  // affect which cue is active or how long it stays.
  readonly property var displayedCue: island.activeCue?.channel === "peek" ? island.activeCue : null
  property var lastDisplayedCue: null
  onDisplayedCueChanged: if (displayedCue) lastDisplayedCue = displayedCue
  Component.onCompleted: if (displayedCue) lastDisplayedCue = displayedCue
  readonly property var presentation: displayedCue || lastDisplayedCue
  readonly property string reason: presentation?.reason ?? ""
  readonly property var osd: reason === "osd" ? presentation.payload : null
  readonly property var agentNote: reason === "agent" || reason === "agentWaiting" ? presentation.payload : null
  readonly property var agendaNote: reason === "agenda" ? presentation.payload : null

  // "notification" | "osd" | "agent" | "battery" | "download" | ...
  readonly property var note: reason === "notification" && island.notify ? island.notify.current : null
  readonly property string kind: note ? "notification"
    : reason === "osd" && osd ? "osd"
    : agentNote ? "agent"
    : agendaNote ? "agenda"
    : reason === "privacy" && island.privacyNote ? "privacy"
    : (reason === "battery" || reason === "batteryCritical") && island.hasBattery ? "battery"
    : reason === "downloadComplete" ? "download"
    : reason === "lyrics" && island.lyricsState === "synced" ? "lyrics"
    : reason === "timer" || (!island.hasMedia && island.timerActive) ? "timer"
    : island.hasMedia ? "media" : "idle"
  // Media and the lyrics glance both carry the cover and the equalizer.
  readonly property bool hasCover: kind === "media" || kind === "lyrics"
  readonly property bool showTimer: kind === "timer"
  FocusDisplayDemand {
    island: root.island
    wanted: root.visible && root.opacity > 0 && root.showTimer && root.island.timerActive
  }
  readonly property bool indicator: kind === "osd" || kind === "battery" || kind === "download" || kind === "agenda" || kind === "privacy" || kind === "agent"
  readonly property bool osdLevel: kind === "osd" && root.osd?.hasProgress
  readonly property bool showBar: osdLevel || kind === "battery"
  readonly property real level: kind === "osd" ? root.osd?.progress ?? 0
    : kind === "battery" ? island.batteryLevel / 100 : 0
  readonly property bool batteryLow: (kind === "battery" && island.batteryNote === "batteryLow")
    || (kind === "notification" && note.urgency === 2)
  // Others from the same app that came in right behind this one, and the
  // rest still waiting their turn.
  readonly property int more: kind === "notification" ? island.notify.burst + island.notify.queue.length : 0
  readonly property int thumbSize: Style.space(22)

  readonly property string preview: island.cfg.statusPreview !== "custom" ? island.cfg.statusPreview
    : island.cfg.statusPrivate.split(",").some(name => name.trim() === note?.app) ? "icon" : "app"
  spacing: Style.spacing.lg
  height: note ? notice.implicitHeight : kind === "idle" ? 0 : Math.max(thumbSize, caption.implicitHeight)
  readonly property bool interactiveNote: !!note && preview === "normal" && (note.actions.length > 0 || note.reply)

  Loader {
    id: notice
    active: !!root.note
    visible: active
    sourceComponent: NotificationPeek {
      screenName: root.screenName
      island: root.island
      entry: root.note
      preview: root.preview
      more: root.more
      room: root.availableWidth
    }
  }

  Rectangle {
    anchors.verticalCenter: parent.verticalCenter
    scale: root.kind === "battery" && root.batteryLow ? 1.1 : 1
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      color: Commons.Color.urgent
      visible: root.kind === "battery" && root.batteryLow
      opacity: 0.15
      SequentialAnimation on opacity {
        running: root.kind === "battery" && root.batteryLow && root.island.animate && Style.duration(1) > 0
        loops: 2
        NumberAnimation { to: 0.42; duration: Style.duration(160); easing.type: Easing.OutCubic }
        NumberAnimation { to: 0.15; duration: Style.duration(120); easing.type: Easing.OutCubic }
      }
    }
    Behavior on scale { NumberAnimation { duration: root.island.animate ? Style.duration(195) : 0; easing.type: Easing.OutCubic } }
    width: root.thumbSize
    height: root.thumbSize
    radius: Style.space(6)
    color: root.indicator ? "transparent" : Util.alpha(Commons.Color.bar.text, 0.08)
    clip: true
    visible: root.kind !== "notification" && root.kind !== "idle"

    Image {
      id: cover
      anchors.fill: parent
      visible: root.hasCover && status === Image.Ready
      source: root.visible && root.hasCover ? root.island.artUrl : ""
      sourceSize: Qt.size(64, 64)
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
    }
    Glyph {
      anchors.centerIn: parent
      visible: !root.hasCover || cover.status !== Image.Ready
      text: root.kind === "download" ? "󰄬"
        : root.kind === "osd" ? (root.osd?.icon ?? "")
        : root.kind === "battery" ? IslandModel.batteryIcon(root.island.batteryLevel, root.island.charging)
        : root.kind === "agenda" ? "󰃰"
        : root.kind === "privacy" ? (root.island.cameraInUse ? "󰄀" : "󰍬")
        : root.kind === "agent" ? AgentModel.glyph(root.agentNote.state)
        : root.showTimer ? "󰔛" : "󰝚"
      color: root.kind === "download" ? Commons.Color.pick("island.success", Commons.Color.accent)
        : root.kind === "agent" && root.agentNote.state === "waiting" ? Commons.Color.warning
        : root.batteryLow || (root.kind === "agent" && root.agentNote.state !== "done") ? Commons.Color.urgent
        : root.kind === "privacy" ? (root.island.cameraInUse
          ? Commons.Color.composed("island.camera", "island.camera-alpha", Commons.Color.accent, 1)
          : Commons.Color.composed("island.mic", "island.mic-alpha", Commons.Color.warning, 1))
        : Commons.Color.accent
      font.family: Style.font.family
      font.pixelSize: Style.font.icon
    }
  }

  // Volume, brightness and battery level. The fill glides between presses
  // so holding a key reads as one motion.
  Item {
    anchors.verticalCenter: parent.verticalCenter
    visible: root.showBar
    width: Style.space(150)
    height: Style.space(8)

    property real animatedLevel: root.level
    Behavior on animatedLevel {
      enabled: root.osdLevel && root.island.animate && Style.duration(1) > 0
      SmoothedAnimation {
        duration: Style.duration(155)
        velocity: 1.45
        reversingMode: SmoothedAnimation.Immediate
        maximumEasingTime: Style.duration(55)
      }
    }

    Rectangle {
      anchors.fill: parent
      radius: height / 2
      color: Util.alpha(Commons.Color.bar.text, 0.15)
    }
    Rectangle {
      height: parent.height
      width: parent.width * Math.max(0, Math.min(1, root.osdLevel ? parent.animatedLevel : root.level))
      radius: height / 2
      color: root.batteryLow ? Commons.Color.urgent : Commons.Color.accent
      Behavior on width {
        enabled: root.kind === "battery" && root.island.animate && Style.duration(1) > 0
        NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
      }
    }
  }

  Text {
    anchors.verticalCenter: parent.verticalCenter
    id: caption
    onTextChanged: if (root.visible && root.hasCover && root.island.animate) crossfade.restart()
    NumberAnimation {
      id: crossfade
      target: caption
      property: "opacity"
      from: 0.62
      to: 1
      duration: Style.duration(140)
      easing.type: Easing.OutCubic
    }
    visible: !root.note && root.kind !== "idle"
    width: root.hasCover ? Math.max(1, Math.min(Style.space(360), root.availableWidth - root.thumbSize - equalizer.implicitWidth - 2 * root.spacing - 2))
      : Math.min(root.osdLevel ? Math.max(implicitWidth, Style.space(44)) : implicitWidth, Style.space(root.kind === "notification" ? 360 : 320))
    wrapMode: root.hasCover ? Text.Wrap : Text.NoWrap
    elide: root.hasCover ? Text.ElideNone : Text.ElideRight
    textFormat: Text.PlainText
    text: root.kind === "download" ? root.island.tr("downloadComplete")
      : root.kind === "osd" ? (root.osd?.hasProgress ? (root.osd?.label ?? "") : (root.osd?.message ?? ""))
      : root.kind === "battery" ? root.island.tr(root.island.batteryNote) + "  " + root.island.batteryLevel + "%"
      : root.kind === "privacy" ? root.island.privacyLabel
      : root.kind === "agent" ? root.island.tr(root.agentNote.key, root.agentNote.arg)
        + (root.agentNote.label ? " · " + root.agentNote.label : "")
      : root.kind === "agenda" ? root.agendaNote.title + "  ·  " + (root.agendaNote.minutes > 0
        ? root.island.tr("eventIn", root.agendaNote.minutes) : root.island.tr("eventNow"))
      : root.kind === "lyrics" ? (root.island.lyricLine !== "" ? root.island.lyricLine : "• • •")
      : root.showTimer ? root.island.tr(root.island.timerPhase) + "  " + IslandModel.clock(root.island.timerRemaining)
      : MediaModel.songLine(root.island.title, root.island.artist, root.island.cfg.songText)
    horizontalAlignment: root.osdLevel ? Text.AlignRight
      : (root.hasCover && root.island.cfg.textAlign === "center" ? Text.AlignHCenter : Text.AlignLeft)
    color: Commons.Color.bar.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
    font.features: { "tnum": 1 }
  }

  Equalizer {
    id: equalizer
    anchors.verticalCenter: parent.verticalCenter
    visible: root.hasCover
    playing: root.island.playing
    animate: root.island.animate
  }
}
