import QtQuick
import QtTest
import "../.." as Notch

Rectangle {
  width: 160; height: 100
  color: "#ffffff"
  Notch.CornerTriangle {
    id: wedge
    x: 3; y: 3
    width: 58; height: 58
    fill: "#22ee55"
    outline: fill
  }
  Notch.StripBattery {
    id: battery
    x: 88; y: 24
    level: 50
    ink: "#2244dd"
  }
  TestCase {
    name: "CornerShapes"
    when: windowShown
    function test_triangle_mirrors_the_outline() {
      for (const right of [false, true]) for (const bottom of [false, true]) {
        wedge.mirrorX = right
        wedge.mirrorY = bottom
        wait(35)
        const pixels = grabImage(wedge)
        compare(pixels.pixel(right ? 47 : 10, bottom ? 47 : 10), "#22ee55")
        compare(pixels.pixel(right ? 10 : 47, bottom ? 10 : 47), "#ffffff")
      }
    }
    function test_compact_battery_fits_the_common_24px_cell() {
      battery.compact = true
      battery.inside = true
      battery.upright = true
      const terminal = findChild(battery, "batteryTerminal")
      verify(battery.height + terminal.height <= 24)
      verify(battery.height > battery.width)
      battery.upright = false
      verify(battery.width + terminal.width <= 26)
      battery.compact = false
    }
    function test_battery_terminal_and_fill_follow_list_orientation() {
      const terminal = findChild(battery, "batteryTerminal")
      const fill = findChild(battery, "batteryFill")
      battery.upright = true
      battery.inside = true
      verify(battery.height > battery.width)
      verify(terminal.y < 0)
      verify(terminal.x > 0)
      compare(fill.y + fill.height, battery.height - battery.inset)
      battery.upright = false
      verify(battery.width > battery.height)
      compare(terminal.x, battery.width)
      compare(fill.x, battery.inset)
    }
  }
}
