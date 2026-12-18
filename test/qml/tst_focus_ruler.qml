import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 360; height: 150
  QtObject {
    id: model
    function tr(key, arg) { return arg === undefined ? key : arg + " min" }
  }
  Notch.FocusTimer {
    id: timer
    configuration: ({focusMinutes: 25, breakMinutes: 5, longBreakMinutes: 15, longBreakEvery: 4})
  }
  Notch.FocusWheel {
    id: picker
    width: parent.width
    island: model
    initialMinutes: 25
    visible: !timer.active
    onStartRequested: (minutes) => timer.startWithDuration(minutes)
  }
  TestCase {
    name: "FocusRuler"
    when: windowShown
    function init() { timer.reset(); picker.select(25) }
    function test_drag_click_scroll_and_start() {
      const ruler = findChild(picker, "focusDurationRuler")
      const x = ruler.width / 2
      mouseDrag(ruler, x, 35, -3 * ruler.pitch, 0)
      compare(picker.draftMinutes, 28)
      mouseClick(ruler, x + 2 * ruler.pitch, 35)
      compare(picker.draftMinutes, 30)
      mouseWheel(ruler, x, 35, 0, 120)
      compare(picker.draftMinutes, 31)
      keyClick(Qt.Key_Left)
      compare(picker.draftMinutes, 30)
      keyClick(Qt.Key_Left)
      mouseClick(findChild(picker, "focusStartButton"))
      compare(timer.total, 29 * 60)
      compare(timer.remaining, 29 * 60)
      verify(!picker.visible)
    }
    function test_keyboard_range() {
      const ruler = findChild(picker, "focusDurationRuler")
      ruler.forceActiveFocus()
      keyClick(Qt.Key_Home)
      keyClick(Qt.Key_Left)
      compare(picker.draftMinutes, 1)
      keyClick(Qt.Key_End)
      keyClick(Qt.Key_Right)
      compare(picker.draftMinutes, 120)
      keyClick(Qt.Key_Home)
      keyClick(Qt.Key_Return)
      compare(timer.total, 60)
    }
  }
}
