import QtQuick
import qs.Commons

Item {
  id: root
  required property var island
  required property bool vertical
  property bool nearBottom: false
  property bool nearLeft: false
  property bool animate: true
  readonly property bool dragging: meter.pressed
  readonly property real pad: Style.space(7)
  signal back()

  function sliderRect() {
    const p = meter.mapToItem(null, 0, 0)
    return { x: p.x, y: p.y, width: meter.width, height: meter.height }
  }

  IslandButton {
    id: backButton
    objectName: "cornerVolumeBack"
    size: Style.space(28)
    glyph: "󰅚"
    label: root.island.tr("a11y_backToCorner")
    x: root.vertical ? (root.width - width) / 2 : root.nearLeft ? root.pad : root.width - width - root.pad
    y: root.vertical ? root.nearBottom ? root.height - height - root.pad : root.pad : (root.height - height) / 2
    onClicked: root.back()
  }

  LevelMeter {
    id: meter
    objectName: "cornerVolumeMeter"
    orientation: root.vertical ? Qt.Vertical : Qt.Horizontal
    label: root.island.tr("level_volume")
    glyph: root.island.levels.muted ? "󰝟" : "󰕾"
    deviceValue: root.island.levels.muted ? 0 : root.island.levels.volume
    animate: root.animate
    x: root.vertical ? (root.width - width) / 2 : root.nearLeft ? backButton.x + backButton.width + root.pad : root.pad
    y: root.vertical ? root.nearBottom ? root.pad : backButton.y + backButton.height + root.pad : (root.height - height) / 2
    width: root.vertical ? Math.min(Style.space(42), root.width - 2 * root.pad) : Math.max(0, root.width - backButton.width - 3 * root.pad)
    height: root.vertical ? Math.max(0, root.height - backButton.height - 3 * root.pad) : implicitHeight
    onAdjust: (percent) => root.island.levels.setVolume(percent)
  }
}
