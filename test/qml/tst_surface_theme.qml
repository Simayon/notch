import QtQuick
import QtTest
import "../.." as Notch

Item {
  Notch.NotchSurface {
    id: theme
    mode: "bar"
    systemGlassy: false
    systemBase: "#fff5eb"
    systemInk: "#1e1912"
  }
  Item {
    palette.windowText: theme.ink
    palette.window: theme.base
    Loader {
      id: child
      sourceComponent: Text { color: palette.windowText }
    }
  }
  TestCase {
    name: "NotchSurface"
    function test_liquid_transparency_and_readability() {
      theme.mode = "liquid-glass"
      verify(theme.pill.a < 0.02)
      verify(theme.panel.a >= 0.42 && theme.panel.a <= 0.88)
      theme.liquidLegibility = false
      compare(theme.panel, theme.pill)
      theme.liquidTransparency = 70
      verify(Math.abs(theme.pill.a - 0.30) < 0.01)
      theme.liquidTransparency = 100
      theme.liquidLegibility = true
      theme.mode = "glass"
      theme.glassTransparency = 75
      verify(Math.abs(theme.pill.a - 0.25) < 0.01)
      theme.glassTransparency = 42
      theme.mode = "bar"
    }
    function test_liquid_text_on_opposite_backdrops() {
      const samples = [
        { base: "#181818", ink: "#eeeeee", behind: 1 },
        { base: "#fff5eb", ink: "#1e1912", behind: 0 },
        { base: "#30363b", ink: "#d0d7de", behind: 1 },
        { base: "#e9e2d4", ink: "#333333", behind: 0 }
      ]
      theme.mode = "liquid-glass"
      for (const sample of samples) {
        theme.systemBase = sample.base
        theme.systemInk = sample.ink
        const a = theme.panel.a, b = sample.behind * (1 - a)
        const background = theme.luminance(theme.panel.r * a + b, theme.panel.g * a + b, theme.panel.b * a + b)
        const text = theme.luminance(theme.ink.r, theme.ink.g, theme.ink.b)
        verify((Math.max(background, text) + 0.05) / (Math.min(background, text) + 0.05) >= 4.49,
          sample.base + " maintains readable contrast")
        verify(a > 0.30 && a < 0.72)
        verify(theme.pill.a < 0.02)
      }
      theme.liquidTransparency = 0
      compare(theme.panel.a, 1)
      theme.liquidTransparency = 100
      theme.systemBase = "#fff5eb"
      theme.systemInk = "#1e1912"
      theme.mode = "bar"
    }
    function test_frosted_backdrop_preserves_clear_glass_and_user_opacity() {
      theme.mode = "liquid-glass"
      const regular = theme.panel.a
      theme.frostedBackdrop = true
      verify(theme.panel.a > 0.15 && theme.panel.a < 0.42)
      verify(theme.panel.a < regular)
      verify(theme.rimReflection < theme.rim)
      verify(theme.pill.a < 0.02)
      const frosted = theme.panel.a
      theme.frostedBackdrop = false
      theme.refractiveBackdrop = true
      verify(theme.panel.a > 0.10 && theme.panel.a < frosted)
      verify(theme.rimReflection < theme.rim * 0.5)
      theme.liquidTransparency = 45
      verify(Math.abs(theme.panel.a - 0.55) < 0.01)
      theme.liquidLegibility = false
      compare(theme.panel, theme.pill)
      theme.frostedBackdrop = false
      theme.refractiveBackdrop = false
      theme.liquidLegibility = true
      theme.liquidTransparency = 100
      theme.mode = "bar"
    }
    function test_panel_tint_is_independent_of_pill() {
      theme.mode = "liquid-glass"
      theme.liquidTransparency = 80
      const pill = theme.pill.a
      for (const mode of ["unfiltered", "frosted", "refractive"]) {
        theme.frostedBackdrop = mode === "frosted"
        theme.refractiveBackdrop = mode === "refractive"
        theme.liquidPanelTint = 100
        const full = theme.panel.a
        theme.liquidPanelTint = 50
        verify(Math.abs(theme.panel.a * 2 - full) < 0.001)
        compare(theme.pill.a, pill)
        theme.liquidPanelTint = 0
        verify(theme.panel.a < 0.02)
        compare(theme.pill.a, pill)
      }
      theme.liquidPanelTint = 100
      theme.liquidTransparency = 100
      theme.frostedBackdrop = false
      theme.refractiveBackdrop = false
      theme.mode = "bar"
    }
    function test_live_switch_and_inherited_contrast() {
      compare(theme.panel, Qt.color("#fff5eb"))
      compare(child.item.color, Qt.color("#1e1912"))
      theme.mode = "black"
      compare(theme.edge, Qt.color("black"))
      compare(theme.panel, Qt.color("black"))
      compare(theme.pill, Qt.color("black"))
      compare(child.item.color, Qt.color("white"))
      theme.mode = "glass"
      verify(theme.edge.a < theme.pill.a && theme.pill.a < theme.panel.a && theme.panel.a < 1)
      compare(child.item.color, Qt.color("#1e1912"))
      theme.mode = "bar"
      theme.systemGlassy = true
      verify(theme.edge.a < theme.panel.a && theme.panel.a < 1)
      theme.systemGlassy = false
      theme.systemInk = "#eaeaea"
      theme.systemBase = "#151515"
      compare(theme.panel, Qt.color("#151515"))
      compare(child.item.color, Qt.color("#eaeaea"))
    }
  }
}
