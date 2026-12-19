import QtQuick
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: root
  property bool available: false
  property string cue: ""
  property string expectedCue: "downloadComplete"
  property bool animate: false
  property string text: ""
  // A cleared USB capacity should not collapse the width mid-fade.
  property string displayedText: ""
  onTextChanged: if (text !== "") displayedText = text
  Component.onCompleted: if (text !== "") displayedText = text
  property color fill: Commons.Color.bar.background
  property color outline: "transparent"
  readonly property real pad: Style.space(9)

  implicitWidth: label.implicitWidth + 2 * pad
  implicitHeight: label.implicitHeight + Style.space(12)
  height: implicitHeight
  visible: available && opacity > 0 && width > 2 * pad
  opacity: available && cue === expectedCue ? 1 : 0
  radius: height / 2
  color: fill
  border.color: outline
  Behavior on opacity {
    enabled: root.animate && root.available
    NumberAnimation {
      duration: Style.duration(root.cue === root.expectedCue ? 180 : 120)
      easing.type: Easing.OutCubic
    }
  }

  Text {
    id: label
    anchors.fill: parent
    anchors.leftMargin: root.pad
    anchors.rightMargin: root.pad
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    text: root.displayedText
    textFormat: Text.PlainText
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    color: Commons.Color.bar.text
  }
}
