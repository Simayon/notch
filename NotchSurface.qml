import QtQuick

QtObject {
  required property string mode
  required property bool systemGlassy
  required property color systemBase
  required property color systemInk

  property int glassTransparency: 42
  property int liquidTransparency: 100
  property int liquidPanelTint: 100
  property int liquidRim: 65
  property bool liquidLegibility: true
  property bool frostedBackdrop: false
  property bool refractiveBackdrop: false
  readonly property bool liquid: mode === "liquid-glass"
  readonly property real rim: liquid ? liquidRim / 100 : 0
  readonly property real rimReflection: rim * (refractiveBackdrop ? 0.4 : frostedBackdrop ? 0.65 : 1)
  readonly property real glassAlpha: Math.max(0.01, 1 - glassTransparency / 100)
  // Keep a tiny alpha so layer blur can still distinguish the lens from empty space.
  readonly property real liquidAlpha: Math.max(0.01, 1 - liquidTransparency / 100)
  readonly property bool black: mode === "black"
  readonly property bool glass: mode === "glass"
  readonly property bool translucent: glass || liquid || (!black && systemGlassy)
  readonly property color ink: black ? "white" : systemInk
  readonly property color base: black ? "black" : systemBase
  readonly property color edge: liquid ? tint(liquidAlpha) : glass ? tint(Math.max(0.01, glassAlpha - (1 - glassAlpha) * 0.43)) : translucent ? tint(Math.min(base.a, 0.35)) : base
  // Use a mostly neutral readability tint so a colored theme doesn't turn
  // clear glass into a large wash of the theme's background color.
  readonly property color liquidTint: {
    if (!liquid || !liquidLegibility) return base
    const neutral = luminance(ink.r, ink.g, ink.b) > luminance(base.r, base.g, base.b) ? 0 : 1
    const lift = neutral * 0.65
    return Qt.rgba(lift + base.r * 0.35, lift + base.g * 0.35, lift + base.b * 0.35, 1)
  }
  readonly property real contrastTint: liquid && liquidLegibility ? readableAlpha(0, liquidTint) : 0
  // Let a blurred backdrop lend the glass its color. Without blur, keep
  // the stronger readability tint because the background retains detail.
  readonly property real panelTint: Math.max(0.01, Math.max(liquidAlpha,
    contrastTint * (refractiveBackdrop ? 0.38 : frostedBackdrop ? 0.56 : 1)) * liquidPanelTint / 100)
  readonly property color panel: liquid
    ? Qt.rgba(liquidTint.r, liquidTint.g, liquidTint.b,
      panelTint)
    : glass ? tint(glassAlpha + (1 - glassAlpha) / 3) : translucent ? tint(Math.min(base.a, 0.88)) : base
  readonly property color pill: liquid ? tint(liquidAlpha) : glass ? tint(glassAlpha) : panel

  // Estimate the worst backdrop from the theme, not desktop pixels. This
  // only recalculates when a theme or preference changes, not during motion.
  function readableAlpha(alpha, tintColor) {
    const inkLight = luminance(ink.r, ink.g, ink.b)
    const baseLight = luminance(tintColor.r, tintColor.g, tintColor.b)
    const brighterInk = inkLight > baseLight
    const backdrop = brighterInk ? 1 : 0
    let low = alpha
    let high = Math.max(low, 0.88)
    for (let i = 0; i < 8; ++i) {
      const a = (low + high) / 2
      const b = backdrop * (1 - a)
      const light = luminance(tintColor.r * a + b, tintColor.g * a + b, tintColor.b * a + b)
      const contrast = (Math.max(light, inkLight) + 0.05) / (Math.min(light, inkLight) + 0.05)
      const correctSide = brighterInk ? light < inkLight : light > inkLight
      if (!correctSide || contrast < 4.5) low = a
      else high = a
    }
    return high
  }

  function luminance(r, g, b) {
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
  }
  function linear(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }

  function tint(alpha) { return Qt.rgba(base.r, base.g, base.b, alpha) }
}
