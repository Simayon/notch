import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 600
  height: 100

  QtObject {
    id: island
    property bool nightLight: false
    property bool doNotDisturb: false
    property bool stayAwake: false
    property bool recording: false
    property int reminderCount: 0
    property string togglesMode: "island"
    property bool animate: false
    property var cfg: ({ motionStyle: "minimal" })
    property var weather: ({ temp: "27°", desc: "Clear" })
    property string weatherGlyph: "󰖙"
    function tr(label) { return label }
    function refreshToggles() {}
    function toggleNightLight() { nightLight = !nightLight }
  }

  Notch.Dock { id: dock; width: 600; height: implicitHeight; island: island }

  TestCase {
    name: "Dock"
    when: windowShown

    function test_toggle_keeps_keyboard_focus() {
      keyClick(Qt.Key_Tab)
      compare(dock.hint, "nightLight")
      keyClick(Qt.Key_Space)
      compare(island.nightLight, true)
      compare(dock.hint, "nightLight")
      keyClick(Qt.Key_Space)
      compare(island.nightLight, false)
    }
  }
}
