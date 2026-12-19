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
      verify(theme.panel.a > 0.40 && theme.panel.a < 0.44)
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
