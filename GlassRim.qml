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

  readonly property real bevel: Math.min(2.7, Math.min(width, height) * 0.16)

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
      x2: rim.width * 0.34; y2: rim.height
      // A narrow upper glint, shaded side, then a weaker reflected lower lip.
      GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.85 * rim.intensity) }
      GradientStop { position: 0.17; color: Qt.rgba(0.92, 0.97, 1, 0.46 * rim.intensity) }
      GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.06 * rim.intensity) }
      GradientStop { position: 0.71; color: Qt.rgba(0, 0, 0, 0.36 * rim.intensity) }
      GradientStop { position: 0.88; color: Qt.rgba(0, 0, 0, 0.14 * rim.intensity) }
      GradientStop { position: 1; color: Qt.rgba(0.94, 0.98, 1, 0.51 * rim.intensity) }
    }
    PathSvg { path: rim.visible ? rim.roundedPath(0.35) + " " + rim.roundedPath(rim.bevel) : "" }
  }
}
