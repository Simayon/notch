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

  // Preserve the current speed when the next progress tick arrives early.
  // A new job starts empty, while a recreated list row starts at its value.
  property bool ready: false
  Component.onCompleted: { level = targetLevel; ready = true }
  onActivityKeyChanged: if (ready) {
    ready = false
    level = 0
    Qt.callLater(function() { ready = true; level = targetLevel })
  }
  onTargetLevelChanged: if (ready) level = targetLevel
  Behavior on level {
    enabled: meter.ready && meter.animate && meter.visible
    SmoothedAnimation {
      id: glide
      velocity: 95
      duration: Style.duration(185)
      maximumEasingTime: Style.duration(60)
      reversingMode: SmoothedAnimation.Immediate
    }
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
        color: Util.alpha(Commons.Color.bar.text, 0.38)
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
    font.features: { "tnum": 1 }
    text: Math.round(meter.level) + "%"
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.bold: true
    color: meter.targetLevel === 100 ? Commons.Color.accent : Commons.Color.bar.text
  }
}
