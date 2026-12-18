import QtQuick
import qs.Commons
import qs.Commons as Commons
import "AgentModel.js" as AgentModel
import "MediaModel.js" as MediaModel

// The island's first page, for a glance: now playing next to what's next
// on the agenda, the newest notifications when the island shows them, the
// focus timer, and a dock of toggles, launchers and the weather along the
// bottom. The month and the world clocks have their own pages. Each part
// can be switched off in the settings.
Column {
  id: root

  required property var island
  property bool shown: false

  readonly property var cfg: island.cfg
  readonly property int calendarWidth: Style.space(196)
  readonly property color lineColor: Util.alpha(Commons.Color.bar.text, 0.2)
  readonly property int rise: Style.space(10)
  readonly property real lyricsWidth: MediaModel.lyricsWidth(width, Style.spacing.xxl,
    Style.space(180), Style.space(160))
  readonly property bool stackCalendar: cfg.showMedia && width < calendarWidth + Style.space(280) + 2 * Style.spacing.xxl
  readonly property bool lyricsBeside: cfg.showMedia && cfg.lyrics && cfg.openLyrics && width - lyricsWidth - Style.spacing.xxl >= Style.space(238) && lyricsWidth > 0

  // One clock for the whole entrance. Each section starts a little after the
  // one above it, so the content cascades down as the body settles.
  property real progress: shown ? 1 : 0
  Behavior on progress { enabled: root.island.animate; NumberAnimation { duration: Style.duration(root.shown ? 155 : 90) } }

  function reveal(index) {
    var t = Math.max(0, Math.min(1, (progress - index * 0.12) / 0.64))
    return 1 - Math.pow(1 - t, 3)
  }

  spacing: Style.spacing.xl

  Row {
    width: parent.width
    spacing: Style.spacing.lg
    opacity: root.reveal(0)
    Repeater {
      model: 2
      Rectangle {
        id: meter
        required property int index
        readonly property var levels: root.island.levels
        readonly property int value: index ? levels.brightness : levels.volume
        readonly property real target: drag.pressed || settle.running ? drag.preview : Math.max(0, Math.min(100, value))
        readonly property int shownValue: Math.round(target)
        readonly property bool motion: root.island.animate && Style.duration(1) > 0
        property real fill: 0
        Component.onCompleted: fill = target
        // Follow a fast sweep closely, then ease the last few pixels into place.
        // Only the artwork coasts. The device always stops at the requested level.
        FrameAnimation {
          running: root.shown && meter.visible && Math.abs(meter.target - meter.fill) > 0.001
          onTriggered: {
            const gap = meter.target - meter.fill
            const speed = Math.min(1, Math.abs(gap) / 16 + drag.velocity / 900)
            const tau = drag.pressed ? 0.032 - 0.021 * speed : 0.061 - 0.036 * speed
            const dt = Math.min(0.05, Math.max(0.001, frameTime))
            meter.fill = !meter.motion || Math.abs(gap) < 0.04 ? meter.target
              : meter.fill + gap * (1 - Math.exp(-dt / tau))
          }
        }
        Timer {
          id: settle
          interval: 280
          onTriggered: drag.velocity = 0
        }
        width: (root.width - Style.spacing.lg) / 2
        height: Style.space(34)
        radius: height / 2
        enabled: value >= 0
        color: Util.alpha(Commons.Color.bar.text, 0.09)
        // Keep the input surface fixed so pressing near an edge never
        // changes the pointer-to-level mapping.
        border.width: drag.pressed ? 1 : 0
        border.color: Util.alpha(Commons.Color.accent, 0.55)
        Rectangle {
          width: parent.width * Math.max(0, Math.min(1, (meter.motion ? meter.fill : meter.target) / 100))
          height: parent.height
          radius: height / 2
          color: Util.alpha(Commons.Color.accent, drag.pressed ? 0.56 : 0.42)
          Behavior on color { ColorAnimation { duration: meter.motion ? Style.duration(105) : 0 } }
        }
        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: (meter.index ? "󰍹" : meter.levels.muted ? "󰝟" : "󰕾") + "  " + (meter.enabled ? meter.shownValue + "%" : "—")
          color: Commons.Color.bar.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        MouseArea {
          id: drag
          property real preview: 0
          property real velocity: 0
          property real lastTime: 0
          property real lastWheel: 0
          property int direction: 0
          property int sent: -1
          anchors.fill: parent
          preventStealing: true
          cursorShape: Qt.PointingHandCursor

          function adjust(next) {
            preview = Math.max(meter.index ? 5 : 0, Math.min(100, next))
            const percent = Math.round(preview)
            if (sent === percent) return
            sent = percent
            if (meter.index) meter.levels.setBrightness(percent)
            else if (meter.levels.audio) {
              meter.levels.audio.volume = percent / 100
              meter.levels.audio.muted = percent === 0
            }
          }

          onPressed: m => {
            settle.stop()
            lastWheel = 0
            lastTime = Date.now()
            velocity = 0
            sent = -1
            adjust(m.x * 100 / width)
          }
          onPositionChanged: m => {
            if (!pressed) return
            const now = Date.now()
            const dt = Math.max(4, now - lastTime)
            const next = m.x * 100 / width
            velocity = 0.65 * velocity + 0.35 * Math.abs(next - preview) * 1000 / dt
            lastTime = now
            adjust(next)
          }
          onReleased: settle.restart()
          onCanceled: settle.restart()
          onWheel: w => {
            // Trackpads supply pixels or fractional detents. Keep the fraction
            // until it adds up to a hardware step, even during async readback.
            const pixels = w.pixelDelta.y || w.pixelDelta.x
            const delta = pixels ? pixels / 10 : (w.angleDelta.y || w.angleDelta.x) / 120
            if (!delta || pressed) return
            const now = Date.now()
            const elapsed = Math.max(4, now - lastWheel)
            const sign = Math.sign(delta)
            if (!settle.running) {
              preview = meter.value
              sent = meter.value
            }
            if (!settle.running || sign !== direction || elapsed > 180) velocity = 0
            else {
              const rate = Math.min(40, Math.abs(delta) * 1000 / elapsed)
              velocity += (rate - velocity) * (1 - Math.exp(-elapsed / 45))
            }
            direction = sign
            lastWheel = now
            const t = Math.max(0, Math.min(1, (velocity - 3) / 22))
            const gain = 1 + (pixels ? 1.25 : 3) * t * t * (3 - 2 * t)
            adjust(preview + delta * gain)
            settle.restart()
          }
        }
      }
    }
  }

  Row {
    id: top
    width: parent.width
    spacing: Style.spacing.xxl
    layoutDirection: !root.lyricsBeside && root.cfg.calendarFirst ? Qt.RightToLeft : Qt.LeftToRight
    opacity: root.reveal(0)
    transform: [
      Scale {
        origin.x: top.width / 2
        xScale: 0.96 + 0.04 * root.reveal(0)
        yScale: xScale
      },
      Translate { y: (1 - root.reveal(0)) * root.rise }
    ]

    MediaCard {
      id: media
      visible: root.cfg.showMedia
      island: root.island
      width: root.lyricsBeside ? parent.width - root.lyricsWidth - parent.spacing
        : root.stackCalendar ? parent.width : Math.max(0, parent.width - root.calendarWidth - 2 * parent.spacing - 1)
      inlineLyrics: !root.lyricsBeside
      anchors.verticalCenter: parent.verticalCenter
    }

    Rectangle {
      visible: root.cfg.showMedia && !root.lyricsBeside && !root.stackCalendar
      width: 1
      height: parent.height
      color: root.lineColor
    }

    TodayCard {
      visible: !root.lyricsBeside && !root.stackCalendar
      island: root.island
      width: root.cfg.showMedia ? root.calendarWidth : top.width
      anchors.verticalCenter: parent.verticalCenter
    }

    Item {
      visible: root.lyricsBeside
      width: root.lyricsWidth
      height: Math.max(Style.space(152), media.height)
      anchors.verticalCenter: parent.verticalCenter
      LyricsColumn {
        anchors.fill: parent
        island: root.island
        visible: root.island.lyricsState === "synced"
      }
      Text {
        anchors.centerIn: parent
        width: parent.width
        visible: root.island.hasMedia && root.island.lyricsState !== "synced"
        text: root.island.tr(root.island.lyricsState === "loading" ? "lyricsLoading" : "lyricsUnavailable")
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        color: Util.alpha(Commons.Color.bar.text, 0.5)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }

  TodayCard {
    visible: root.lyricsBeside || root.stackCalendar
    island: root.island
    width: parent.width
    opacity: root.reveal(1)
  }

  // The newest notifications still open, when the island shows them. A
  // click goes to the notifications page.
  Column {
    id: recent
    readonly property var rows: root.island.notify ? root.island.notify.liveRows : []
    visible: root.island.notificationsLive && rows.length > 0
    width: parent.width
    spacing: Style.spacing.xs
    opacity: root.reveal(1)
    transform: Translate { y: (1 - root.reveal(1)) * root.rise }

    Repeater {
      model: recent.rows.slice(0, 2)
      Rectangle {
        id: note
        required property var modelData
        required property int index
        width: recent.width
        height: Style.space(30)
        radius: Style.space(8)
        color: Util.alpha(Commons.Color.bar.text, noteMouse.containsMouse ? 0.1 : 0.05)
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.spacing.md
          anchors.rightMargin: Style.spacing.md
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.spacing.md
          NotificationIcon {
            anchors.verticalCenter: parent.verticalCenter
            row: note.modelData
            size: Style.space(18)
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - Style.space(18) - more.width - 2 * parent.spacing
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: (note.modelData.app ? note.modelData.app + "  ·  " : "") + (note.modelData.summary || note.modelData.body)
            color: note.modelData.urgency === 2 ? Commons.Color.urgent : Commons.Color.bar.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            font.bold: !note.modelData.read
          }
          Text {
            id: more
            anchors.verticalCenter: parent.verticalCenter
            visible: note.index === 0 && recent.rows.length > 2
            width: visible ? implicitWidth : 0
            text: root.island.tr("nt_more", recent.rows.length - 2)
            color: Util.alpha(Commons.Color.bar.text, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }
        }
        MouseArea {
          id: noteMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.island.showPage("notifications")
        }
      }
    }
  }

  // AI agents that need you, are working or just finished (setting
  // `agents`); the newest two. A click raises the agent's window when its
  // pid or address is known.
  Column {
    id: agents
    readonly property var rows: root.cfg.agents ? AgentModel.ordered(root.island.agentSessions) : []
    visible: rows.length > 0
    width: parent.width
    spacing: Style.spacing.xs
    opacity: root.reveal(1)
    transform: Translate { y: (1 - root.reveal(1)) * root.rise }

    Repeater {
      model: agents.rows.slice(0, 2)
      Rectangle {
        id: agent
        required property var modelData
        required property int index
        readonly property bool known: modelData.pid > 0 || modelData.address !== ""
        readonly property bool waiting: modelData.state === "waiting"
        readonly property string title: AgentModel.sessionLabel(modelData)
        readonly property string status: root.island.tr("agent_" + modelData.state)
        width: agents.width
        height: Style.space(30)
        radius: Style.space(8)
        color: Util.alpha(Commons.Color.bar.text, agentMouse.containsMouse ? 0.1 : 0.05)
        Behavior on color { ColorAnimation { duration: 120 } }
        Accessible.role: Accessible.Button
        Accessible.name: root.island.tr("a11y_agentRow", agent.title + ", " + agent.status)
        Accessible.onPressAction: if (agent.known) root.island.agentFocus(agent.modelData)
        Row {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.spacing.md
          anchors.rightMargin: Style.spacing.md
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.spacing.md
          Item {
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(18)
            height: Style.space(18)
            Glyph {
              anchors.centerIn: parent
              text: AgentModel.glyph(agent.modelData.state)
              color: agent.waiting || agent.modelData.state === "error" ? Commons.Color.urgent : Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.icon
            }
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - Style.space(18) - statusText.width - extra.width - 3 * parent.spacing
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: agent.title
            color: agent.waiting ? Commons.Color.urgent : Commons.Color.bar.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            font.bold: agent.waiting
          }
          Text {
            id: statusText
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: agent.status
            color: Util.alpha(Commons.Color.bar.text, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: agent.waiting
          }
          Text {
            id: extra
            anchors.verticalCenter: parent.verticalCenter
            visible: agent.index === 0 && agents.rows.length > 2
            width: visible ? implicitWidth : 0
            text: root.island.tr("nt_more", agents.rows.length - 2)
            color: Util.alpha(Commons.Color.bar.text, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }
        }
        MouseArea {
          id: agentMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: agent.known ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: if (agent.known) root.island.agentFocus(agent.modelData)
        }
      }
    }
  }

  Rectangle {
    visible: root.cfg.showTimer || root.cfg.showDock
    width: parent.width
    height: 1
    color: root.lineColor
    opacity: root.reveal(1)
    transform: Scale { origin.x: root.width / 2; xScale: root.reveal(1) }
  }

  TimerRow {
    visible: root.cfg.showTimer
    island: root.island
    width: parent.width
    opacity: root.reveal(2)
    transform: Translate { y: (1 - root.reveal(2)) * root.rise }
  }

  Dock {
    visible: root.cfg.showDock
    island: root.island
    width: parent.width
    opacity: root.reveal(3)
    transform: Translate { y: (1 - root.reveal(3)) * root.rise }
  }
}
