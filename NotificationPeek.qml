import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: panel
  required property var island
  property string screenName: ""
  required property var entry
  required property string preview
  required property int more
  required property real room
  readonly property bool details: preview === "normal"
  readonly property bool iconOnly: preview === "icon"
  readonly property bool progress: !iconOnly && !!entry?.hasProgress
  readonly property bool picture: details && !!(entry?.image || entry?.iconFile)
  readonly property bool critical: entry?.urgency === 2
  readonly property bool quiet: entry?.urgency === 0
  readonly property bool bluetooth: entry?.motif === "bluetooth"
  readonly property bool lowBattery: entry?.motif === "battery"
  readonly property bool motion: island.animate && island.cfg.motionStyle !== "minimal"
  readonly property string identity: entry?.key || ""
  readonly property string presentation: identity + (entry?.outcome || "")
  readonly property int gutter: Style.spacing.lg
  readonly property bool interactive: details && !!entry && (entry.actions.length > 0 || entry.reply)
  readonly property bool held: hover.hovered && interactive && visible
  onHeldChanged: if (island) island.actionHovers = Math.max(0, island.actionHovers + (held ? 1 : -1))
  Component.onDestruction: if (held && island) island.actionHovers--
  implicitWidth: iconOnly ? icon.width : Math.min(room, Style.space(picture || interactive ? 380 : progress ? 338 : 320))
  implicitHeight: Math.max(icon.height, iconOnly ? 0 : contents.implicitHeight)
  HoverHandler { id: hover }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: panel.island.openOn("notifications", panel.screenName)
  }

  // Only a new notification starts the entrance, never a replacement tick.
  property real phase: 1
  function reveal() {
    entrance.stop()
    phase = motion ? (entry?.outcome ? 0.32 : 0) : 1
    if (motion) entrance.start()
  }
  onPresentationChanged: if (identity) reveal()
  NumberAnimation {
    id: entrance
    target: panel
    property: "phase"
    to: 1
    duration: Style.duration(panel.quiet ? 165 : panel.critical ? 135 : panel.picture || panel.interactive ? 215 : 180)
    easing.type: Easing.Bezier
    easing.bezierCurve: panel.critical ? [0.12,0.88,0.22,1,1,1] : Style.easeOut
  }
  opacity: phase
  transform: Translate { y: -(1 - panel.phase) * Style.space(panel.quiet ? 1 : panel.critical ? 6 : 4) }

  NotificationIcon {
    id: icon
    row: panel.entry
    size: Style.space(panel.picture ? 52 : panel.iconOnly ? 24 : 32)
    anchors.verticalCenter: parent.verticalCenter
    transform: Scale {
      origin.x: icon.width / 2
      origin.y: icon.height / 2
      xScale: panel.bluetooth ? 0.78 + 0.22 * panel.phase : 1
      yScale: panel.picture ? 0.95 + 0.05 * panel.phase : 1
    }
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      color: "transparent"
      border.width: Style.space(2)
      border.color: Commons.Color.urgent
      opacity: panel.critical || panel.lowBattery ? Math.sin(panel.phase * Math.PI) : 0
    }
  }

  Column {
    id: contents
    visible: !panel.iconOnly
    x: icon.width + panel.gutter
    width: Math.max(1, panel.width - x)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.spacing.xs
    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: (panel.more ? panel.island.tr("nt_more", panel.more) + "  " : "")
        + (panel.details && panel.entry?.summary || panel.entry?.app || "")
      color: panel.critical || panel.lowBattery ? Commons.Color.urgent : Commons.Color.bar.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.bold: true
      wrapMode: Text.Wrap
      maximumLineCount: 2
      elide: Text.ElideRight
    }
    Text {
      width: parent.width
      visible: text !== ""
      textFormat: Text.PlainText
      text: panel.details && panel.island.cfg.notifyBody ? panel.entry?.body || "" : ""
      color: Util.alpha(Commons.Color.bar.text, 0.78)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.Wrap
      maximumLineCount: panel.progress ? 1 : 3
      elide: Text.ElideRight
      opacity: Math.max(0, (panel.phase - 0.25) / 0.75)
      transform: Translate { y: (1 - panel.phase) * Style.space(8) }
    }
    ActivityMeter {
      width: parent.width
      visible: panel.progress
      animate: panel.island.animate
      percent: panel.entry?.progress || 0
      activityKey: panel.identity
    }
    Flow {
      id: actions
      width: parent.width
      spacing: Style.spacing.sm
      visible: panel.interactive
      opacity: Math.max(0, (panel.phase - 0.48) / 0.52)
      transform: Translate { y: (1 - actions.opacity) * Style.space(5) }
      IslandPill {
        visible: !!panel.entry?.reply
        compact: true
        label: panel.island.tr("nt_reply")
        onClicked: panel.island.openOn("notifications", panel.screenName)
      }
      Repeater {
        model: panel.interactive ? panel.entry.actions.slice(0, 3) : []
        IslandPill {
          required property var modelData
          compact: true
          label: modelData.text.length > 18 ? modelData.text.slice(0, 17) + "…" : modelData.text
          onClicked: {
            const key = panel.identity
            const notify = panel.island.notify
            notify.invoke(key, modelData.id)
            if (/^(dismiss|close)$/i.test(modelData.id)) notify.dismiss(key)
          }
        }
      }
    }
  }
}
