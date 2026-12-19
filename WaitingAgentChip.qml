import QtQuick
import qs.Commons
import qs.Commons as Commons
import "AgentModel.js" as AgentModel

Rectangle {
  id: root
  required property var island
  property bool available: false
  property bool animate: true
  property color fill: Commons.Color.bar.background
  property color outline: "transparent"
  readonly property var waiting: island.waitingAgents
  readonly property var single: waiting.length === 1 ? waiting[0] : null
  readonly property bool canJump: AgentModel.hasFocusHint(single)
  readonly property bool hovered: pointer.containsMouse
  readonly property string label: single ? island.tr("agentWaiting", AgentModel.sessionLabel(single))
    : waiting.length ? island.tr("agentsWaitingCount", waiting.length) : ""
  signal activated(var session)

  implicitWidth: caption.implicitWidth + Style.space(58)
  implicitHeight: Style.space(32)
  height: implicitHeight
  visible: opacity > 0 && width >= Style.space(110)
  enabled: available && waiting.length > 0
  opacity: enabled ? 1 : 0
  radius: height / 2
  color: fill
  border.color: hovered ? Commons.Color.warning : outline
  border.width: 1
  Behavior on opacity {
    enabled: root.animate
    NumberAnimation { duration: Style.duration(135); easing.type: Easing.OutCubic }
  }

  Accessible.role: Accessible.Button
  Accessible.name: label
  Accessible.onPressAction: if (enabled) activated(canJump ? single : null)

  AgentHat {
    id: hat
    x: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    size: Style.space(20)
    agent: root.waiting[0]?.agent ?? ""
    styleChoice: root.island.cfg?.agentHatStyle ?? "agent"
    muted: root.island.doNotDisturb === true
  }
  Text {
    id: caption
    anchors.left: hat.right
    anchors.leftMargin: Style.space(4)
    anchors.right: arrow.left
    anchors.rightMargin: Style.space(7)
    anchors.verticalCenter: parent.verticalCenter
    text: root.label
    textFormat: Text.PlainText
    elide: Text.ElideRight
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.weight: Font.DemiBold
    color: Commons.Color.bar.text
  }
  Text {
    id: arrow
    anchors.right: parent.right
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    text: root.canJump ? "↗" : "›"
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    color: Commons.Color.warning
  }
  MouseArea {
    id: pointer
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.activated(root.canJump ? root.single : null)
  }
}
