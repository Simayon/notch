import QtQuick

QtObject {
  required property string mode
  required property bool systemGlassy
  required property color systemBase
  required property color systemInk

  property int glassTransparency: 42
  property int liquidTransparency: 100
  property int liquidRim: 65
  property bool liquidLegibility: true
  readonly property bool liquid: mode === "liquid-glass"
  readonly property real rim: liquid ? liquidRim / 100 : 0
  readonly property real glassAlpha: Math.max(0.01, 1 - glassTransparency / 100)
  // Keep a tiny alpha so layer blur can still distinguish the lens from empty space.
  readonly property real liquidAlpha: Math.max(0.01, 1 - liquidTransparency / 100)
  readonly property bool black: mode === "black"
  readonly property bool glass: mode === "glass"
  readonly property bool translucent: glass || liquid || (!black && systemGlassy)
  readonly property color ink: black ? "white" : systemInk
  readonly property color base: black ? "black" : systemBase
  readonly property color edge: liquid ? tint(liquidAlpha) : glass ? tint(Math.max(0.01, glassAlpha - (1 - glassAlpha) * 0.43)) : translucent ? tint(Math.min(base.a, 0.35)) : base
  readonly property color panel: liquid ? tint(liquidLegibility ? Math.max(liquidAlpha, 0.42) : liquidAlpha)
    : glass ? tint(glassAlpha + (1 - glassAlpha) / 3) : translucent ? tint(Math.min(base.a, 0.88)) : base
  readonly property color pill: liquid ? tint(liquidAlpha) : glass ? tint(glassAlpha) : panel

  function tint(alpha) { return Qt.rgba(base.r, base.g, base.b, alpha) }
}
