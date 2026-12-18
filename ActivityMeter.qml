import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: meter
  required property string activityKey
  required property int percent
  required property bool animate
  readonly property int targetLevel: Math.max(0, Math.min(100, percent))
  property real level: 0
  implicitHeight: Math.max(Style.space(18), label.implicitHeight)
  Accessible.role: Accessible.ProgressBar
  Accessible.name: label.text

  function advance() {
    glide.stop()
    if (!animate || !Style.duration(1)) level = targetLevel
    else glide.start()
  }
  onActivityKeyChanged: { glide.stop(); level = 0; Qt.callLater(advance) }
  onTargetLevelChanged: Qt.callLater(advance)
  Component.onCompleted: advance()
  NumberAnimation {
    id: glide
    target: meter
    property: "level"
    to: meter.targetLevel
    duration: Style.duration(190)
    easing.type: Easing.Bezier
    easing.bezierCurve: [0.19, 0.74, 0.27, 1, 1, 1]
  }
  Rectangle {
    anchors.left: parent.left
    anchors.right: label.left
    anchors.rightMargin: Style.spacing.lg
    anchors.verticalCenter: parent.verticalCenter
    height: Style.space(8)
    radius: height / 2
    color: Util.alpha(Commons.Color.bar.text, 0.15)
    Rectangle {
      height: parent.height
      radius: height / 2
      width: parent.width * meter.level / 100
      color: Commons.Color.accent
      Rectangle {
        visible: parent.width > height * 2
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: height
        height: parent.height
        radius: height / 2
        color: Util.alpha("white", 0.38)
        opacity: glide.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(110) } }
      }
    }
  }
  Text {
    id: label
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(50)
    horizontalAlignment: Text.AlignRight
    textFormat: Text.PlainText
    text: Math.round(meter.level) + "%"
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.bold: true
    color: meter.targetLevel === 100 ? Commons.Color.accent : Commons.Color.bar.text
  }
}
