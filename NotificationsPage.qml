import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import "NotificationModel.js" as NM

// The inbox and its history are separate views, each grouped by sender.
// Silence, mark read, close all and clear the history along the top.
Column {
  id: root

  required property var island
  required property real viewportHeight
  readonly property var notify: island.notify
  enabled: !island.captureDemo
  readonly property var live: !island.captureDemo && notify ? notify.liveRows : []
  readonly property var earlier: island.captureDemo ? island.captureRows : (notify ? notify.historyRows : [])
  readonly property bool showHistory: island.captureDemo || island.notificationHistoryView
  readonly property var groups: NM.groupByApp(showHistory ? earlier : live)
  function pickHistory(value) {
    if (showHistory === value) return
    island.notificationHistoryView = value
  }
  onShowHistoryChanged: {
    folds = ({})
    Qt.callLater(list.positionViewAtBeginning)
  }
  readonly property color textColor: palette.windowText
  readonly property color dimColor: Util.alpha(palette.windowText, 0.72)
  // Groups folded by hand; big groups start folded.
  property var folds: ({})
  property real now: Date.now()
  readonly property var order: NM.keyboardOrder(groups, folds, [])
  onOrderChanged: island.keyboardOrder = order
  Component.onCompleted: island.keyboardOrder = order

  spacing: Style.spacing.lg

  Timer {
    interval: 30000
    repeat: true
    running: root.visible && root.island.isOpen
    onTriggered: root.now = Date.now()
  }

  // Off, or standing by: say so instead of an empty list.
  Text {
    width: parent.width
    visible: !root.notify
    wrapMode: Text.WordWrap
    text: root.island.tr(root.island.notificationsStandby ? "note_notifyStandby" : "note_notifyOff")
    color: root.dimColor
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Row {
    id: tabs
    visible: !!root.notify
    spacing: Style.spacing.sm
    IslandPill {
      objectName: "inboxTab"
      label: root.island.tr("nt_active") + " (" + root.live.length + ")"
      on: !root.showHistory
      onClicked: root.pickHistory(false)
    }
    IslandPill {
      objectName: "historyTab"
      label: root.island.tr("nt_history") + " (" + root.earlier.length + ")"
      on: root.showHistory
      onClicked: root.pickHistory(true)
    }
  }

  Flow {
    id: actions
    width: parent.width
    visible: !!root.notify
    spacing: Style.spacing.sm
    IslandPill {
      glyph: "󰂛"
      label: root.island.tr("nt_dnd")
      on: !!root.notify && root.notify.doNotDisturb
      onClicked: root.island.toggleDoNotDisturb()
    }
    IslandPill {
      visible: !root.showHistory
      enabled: root.live.length > 0
      opacity: enabled ? 1 : 0.45
      objectName: "markInboxRead"
      label: root.island.tr("nt_markRead")
      onClicked: if (enabled) root.notify.markAllRead()
    }
    IslandPill {
      visible: !root.showHistory
      enabled: root.live.length > 0
      opacity: enabled ? 1 : 0.45
      objectName: "closeInbox"
      label: root.island.tr("nt_dismissAll")
      onClicked: {
        if (!enabled) return
        root.notify.dismissAll()
        root.island.closePanel()
      }
    }
    IslandPill {
      visible: root.showHistory
      enabled: root.earlier.length > 0
      opacity: enabled ? 1 : 0.45
      objectName: "clearNotificationHistory"
      label: root.island.tr("nt_clear")
      onClicked: if (enabled) root.notify.clearHistory()
    }
  }

  // Nothing at all.
  Column {
    width: parent.width
    visible: !!root.notify && root.groups.length === 0
    spacing: Style.spacing.sm
    topPadding: Style.spacing.lg
    bottomPadding: Style.spacing.lg
    Glyph {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.island.doNotDisturb ? "󰂛" : "󰂚"
      color: Util.alpha(Commons.Color.accent, 0.8)
      font.family: Style.font.family
      font.pixelSize: Style.font.icon + Style.space(10)
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.island.tr(root.showHistory ? "nt_noHistory" : "nt_empty")
      color: root.textColor
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.bold: true
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap
      visible: !root.showHistory
      text: root.island.tr("nt_emptyHint")
      color: root.dimColor
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }

  ListView {
    id: list
    visible: root.groups.length > 0
    width: root.width
    height: Math.max(0, root.viewportHeight - tabs.height - actions.height - 2 * root.spacing)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    spacing: Style.spacing.lg
    model: root.groups
    Controls.ScrollBar.vertical: Controls.ScrollBar {
      policy: list.contentHeight > list.height ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
    }

    delegate: NotificationGroup {
      required property var modelData
      island: root.island
      group: modelData
      width: list.width - Style.space(12)
      now: root.now
      folded: NM.isFolded(root.folds, modelData)
      onFoldToggled: {
        const next = Object.assign({}, root.folds)
        next[modelData.key] = !folded
        root.folds = next
      }
    }

    // Only account for cards actually visible after scrolling settles.
    function collect() {
      if (!root.notify?.reading || !visible || moving) return
      for (const item of contentItem.children) {
        if (item.recordVisible && item.y < contentY + height && item.y + item.height > contentY)
          item.recordVisible(contentY - item.y, height)
      }
    }
    onContentYChanged: settle.restart()
    onContentHeightChanged: settle.restart()
    onMovementEnded: settle.restart()
    onModelChanged: settle.restart()
    Timer { id: settle; interval: 250; onTriggered: list.collect() }

    Connections {
      target: root.island
      function onKeyboardKeyChanged() { Qt.callLater(list.revealSelection) }
      function onIsOpenChanged() {
        if (root.island.isOpen) {
          list.positionViewAtBeginning()
          settle.restart()
        }
      }
    }
    function revealSelection() {
      if (!root.island.keyboardMode) return
      const key = root.island.keyboardKey
      const index = root.groups.findIndex(g => g.rows.some(r => r.key === key))
      if (index >= 0 && !itemAtIndex(index)) positionViewAtIndex(index, ListView.Beginning)
    }
    Component.onCompleted: { settle.restart(); Qt.callLater(revealSelection) }
  }
}
