import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons

// One arc of a glance: a faint track with the value drawn over it.
Item {
  id: root
  property real fraction: 0
  property real lineWidth: Style.space(3)
  property color color: Commons.Color.accent
  property bool animate: true
  property real colorReveal: 1
  readonly property real arcLength: (sweep - 0.1) * shown
  readonly property real gray: color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
  readonly property real relativeStart: ((startAngle + 45) % 360 + 360) % 360
  function revealSegment(turn) {
    const start = Math.max(0, turn * 360 - relativeStart)
    const end = Math.min(arcLength, turn * 360 + 360 * colorReveal - relativeStart)
    return [start, Math.max(0, end - start)]
  }
  // 360 is a closed ring; 270 starting at 135 is an open gauge with its gap at the bottom.
  property real sweep: 360
  property real startAngle: -90
  readonly property real shown: Math.max(0, Math.min(1, fraction))
  Behavior on fraction {
    enabled: root.animate
    NumberAnimation { duration: Style.duration(420); easing.type: Easing.OutCubic }
  }
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: Util.alpha(Commons.Color.bar.text, 0.16)
      strokeWidth: root.lineWidth
      fillColor: "transparent"
      PathAngleArc {
        centerX: root.width / 2; centerY: root.height / 2
        radiusX: (root.width - root.lineWidth) / 2; radiusY: radiusX
        startAngle: root.startAngle; sweepAngle: root.sweep - 0.1
      }
    }
    ShapePath {
      strokeColor: root.colorReveal >= 1 ? root.color : Qt.rgba(root.gray, root.gray, root.gray, root.color.a)
      strokeWidth: root.lineWidth
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      PathAngleArc {
        centerX: root.width / 2; centerY: root.height / 2
        radiusX: (root.width - root.lineWidth) / 2; radiusY: radiusX
        startAngle: root.startAngle; sweepAngle: (root.sweep - 0.1) * root.shown
      }
    }
  }
  Repeater {
    model: root.colorReveal > 0 && root.colorReveal < 1 ? 2 : 0
    Shape {
      required property int index
      readonly property var segment: root.revealSegment(index)
      anchors.fill: parent
      visible: segment[1] > 0
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: root.color
        strokeWidth: root.lineWidth
        fillColor: "transparent"
        capStyle: ShapePath.FlatCap
        PathAngleArc {
          centerX: root.width / 2; centerY: root.height / 2
          radiusX: (root.width - root.lineWidth) / 2; radiusY: radiusX
          startAngle: root.startAngle + segment[0]; sweepAngle: segment[1]
        }
      }
    }
  }
}
