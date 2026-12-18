import QtQuick
import QtQuick.Shapes

// A rounded right triangle hugging the two outside screen edges.
// Only the outline is mirrored; text and icons keep their usual orientation.
Shape {
  id: root
  property bool mirrorX: true
  property bool mirrorY: false
  property color fill: "transparent"
  property color outline: "transparent"
  property real line: 1
  readonly property real inset: Math.max(0, line / 2)
  preferredRendererType: Shape.CurveRenderer
  function xx(f) { return root.inset + (width - 2 * root.inset) * (mirrorX ? 1 - f : f) }
  function yy(f) { return root.inset + (height - 2 * root.inset) * (mirrorY ? 1 - f : f) }
  ShapePath {
    fillColor: root.fill
    strokeColor: root.outline
    strokeWidth: root.line
    startX: root.xx(0.12); startY: root.yy(0)
    PathLine { x: root.xx(0.85); y: root.yy(0) }
    PathQuad { controlX: root.xx(0.99); controlY: root.yy(0); x: root.xx(0.90); y: root.yy(0.10) }
    PathLine { x: root.xx(0.10); y: root.yy(0.90) }
    PathQuad { controlX: root.xx(0); controlY: root.yy(0.99); x: root.xx(0); y: root.yy(0.85) }
    PathLine { x: root.xx(0); y: root.yy(0.12) }
    PathQuad { controlX: root.xx(0); controlY: root.yy(0); x: root.xx(0.12); y: root.yy(0) }
  }
}
