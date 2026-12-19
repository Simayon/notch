import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 80
  height: 60

  QtObject {
    id: model
    property int consumers: 0
    property bool animate: false
    property bool timerActive: timer.active
    property int timerRemaining: timer.remaining
    property var cfg: ({defaultGlance: "focus-timer", ringActivity: true})
    property string centerCueKind: ""
    function adjustFocusDisplayConsumers(delta) { consumers += delta }
  }

  Notch.FocusTimer {
    id: timer
    configuration: ({focusMinutes: 25, breakMinutes: 5, longBreakMinutes: 15, longBreakEvery: 4})
    displayActive: model.consumers > 0
  }

  Notch.CornerRingsCenter {
    id: corner
    island: model
  }

  Notch.FocusDisplayDemand {
    id: second
    island: model
    wanted: false
  }

  TestCase {
    name: "VisibleFocusDisplayDemand"
    when: windowShown

    function test_shared_clock_pauses_and_catches_up() {
      verify(timer.startTest())
      compare(corner.text, "0:10")
      compare(model.consumers, 1)
      second.wanted = true
      compare(model.consumers, 2)
      tryCompare(timer, "remaining", 9, 1600)
      compare(corner.text, "0:09")

      timer.toggle()
      const paused = timer.remaining
      wait(1150)
      compare(timer.remaining, paused)
      timer.toggle()

      second.wanted = false
      model.centerCueKind = "batteryCritical"
      compare(model.consumers, 0)
      const hidden = timer.remaining
      wait(1100)
      compare(timer.remaining, hidden)
      model.centerCueKind = ""
      compare(model.consumers, 1)
      verify(timer.remaining < hidden)
      compare(corner.text, "0:0" + timer.remaining)
      timer.reset()
      compare(model.consumers, 0)
    }
  }
}
