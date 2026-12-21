import QtQuick
import QtQuick.Shapes

// The scene graph draws the rim directly. No Canvas texture to repaint and
// upload while the pill changes size, and no capture of the desktop.
Shape {
  id: rim
  required property real radius
  required property real intensity
  property bool resizing: false
  preferredRendererType: Shape.CurveRenderer
  visible: !resizing && width >= 4 && height >= 4 && intensity > 0

  readonly property real bevel: Math.min(5.2, Math.min(width, height) * 0.21)
  readonly property real lip: Math.min(1.35, bevel * 0.48)

  function roundedPath(inset) {
    const x = inset, y = inset, w = width - 2 * inset, h = height - 2 * inset
    const r = Math.max(0, Math.min(radius - inset, w / 2, h / 2))
    return "M " + (x + r) + " " + y
      + " H " + (x + w - r) + " A " + r + " " + r + " 0 0 1 " + (x + w) + " " + (y + r)
      + " V " + (y + h - r) + " A " + r + " " + r + " 0 0 1 " + (x + w - r) + " " + (y + h)
      + " H " + (x + r) + " A " + r + " " + r + " 0 0 1 " + x + " " + (y + h - r)
      + " V " + (y + r) + " A " + r + " " + r + " 0 0 1 " + (x + r) + " " + y + " Z"
  }

  ShapePath {
    strokeWidth: -1
    fillRule: ShapePath.OddEvenFill
    fillGradient: LinearGradient {
      x1: 0; y1: 0
      x2: rim.width * 0.58; y2: rim.height
      GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.95 * rim.intensity) }
      GradientStop { position: 0.24; color: Qt.rgba(0.96, 0.99, 1, 0.53 * rim.intensity) }
      GradientStop { position: 0.53; color: Qt.rgba(1, 1, 1, 0.08 * rim.intensity) }
      GradientStop { position: 0.77; color: Qt.rgba(0, 0, 0, 0.22 * rim.intensity) }
      GradientStop { position: 1; color: Qt.rgba(0.94, 0.98, 1, 0.64 * rim.intensity) }
    }
    PathSvg { path: rim.visible ? rim.roundedPath(0.25) + " " + rim.roundedPath(rim.lip) : "" }
  }

  ShapePath {
    strokeWidth: -1
    fillRule: ShapePath.OddEvenFill
    fillGradient: LinearGradient {
      x1: rim.width * 0.72; y1: 0
      x2: rim.width * 0.25; y2: rim.height
      GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.30 * rim.intensity) }
      GradientStop { position: 0.42; color: Qt.rgba(0, 0, 0, 0.04 * rim.intensity) }
      GradientStop { position: 0.63; color: Qt.rgba(1, 1, 1, 0.02 * rim.intensity) }
      GradientStop { position: 1; color: Qt.rgba(0.88, 0.96, 1, 0.37 * rim.intensity) }
    }
    PathSvg { path: rim.visible ? rim.roundedPath(rim.lip) + " " + rim.roundedPath(rim.bevel) : "" }
  }
}
