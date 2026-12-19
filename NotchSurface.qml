import QtQuick

QtObject {
  required property string mode
  required property bool systemGlassy
  required property color systemBase
  required property color systemInk

  readonly property bool black: mode === "black"
  readonly property bool glass: mode === "glass"
  readonly property bool translucent: glass || (!black && systemGlassy)
  readonly property color ink: black ? "white" : systemInk
  readonly property color base: black ? "black" : systemBase
  readonly property color edge: glass ? tint(0.40) : translucent ? tint(Math.min(base.a, 0.35)) : base
  readonly property color panel: glass ? tint(0.72) : translucent ? tint(Math.min(base.a, 0.88)) : base
  readonly property color pill: glass ? tint(0.58) : panel

  function tint(alpha) { return Qt.rgba(base.r, base.g, base.b, alpha) }
}
