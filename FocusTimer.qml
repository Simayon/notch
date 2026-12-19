import QtQuick
import "FocusModel.js" as FocusModel

// Platform-independent controller. OS notifications belong to the host.
Item {
  id: root
  required property var configuration
  property bool displayActive: false
  readonly property var lengths: FocusModel.lengths(configuration)
  property var session: FocusModel.create(lengths)
  property real now: Date.now()
  readonly property string phase: session.phase
  readonly property int rounds: session.rounds
  readonly property bool running: session.running
  readonly property int remaining: Math.ceil(remainingNow() / 1000)
  readonly property int total: session.totalMs / 1000
  readonly property bool active: FocusModel.active(session)
  readonly property bool testRun: session.testRun === true
  signal phaseEnded(string phase, bool completed, int rounds, real deadline, real totalMs)

  // Reading now ensures the display reacts to the boundary timer.
  function remainingNow() { return FocusModel.remaining(session, now) }
  function remainingAt(time) { return FocusModel.remaining(session, time) }
  onLengthsChanged: if (session) session = FocusModel.resize(session, lengths)
  onSessionChanged: {
    now = Date.now()
    armAlarm()
    refreshDisplay()
  }
  onDisplayActiveChanged: refreshDisplay()

  function toggle() {
    finish()
    session = FocusModel.toggle(session, Date.now())
  }
  function startWithDuration(minutes) {
    var next = FocusModel.startFocus(session, minutes, Date.now())
    if (next === session) return false
    session = next
    return true
  }
  function startTest() {
    var next = FocusModel.startTest(session, Date.now())
    if (next === session) return false
    session = next
    return true
  }
  function reset() {
    var next = FocusModel.create(lengths)
    if (testRun) next.rounds = rounds
    session = next
  }
  function skip() {
    var finished = phase
    var completedRounds = rounds
    var oldDeadline = session.deadline
    var oldTotal = session.totalMs
    session = FocusModel.advance(session, Date.now(), lengths)
    phaseEnded(finished, false, completedRounds, oldDeadline, oldTotal)
  }
  function armAlarm() {
    alarm.stop()
    if (!session.running) return
    alarm.interval = Math.max(1, session.deadline - Date.now())
    alarm.start()
  }
  function finish() {
    var finished = phase
    var completedRounds = rounds
    var oldDeadline = session.deadline
    var oldTotal = session.totalMs
    var next = FocusModel.finish(session, Date.now(), lengths)
    if (next === session) return false
    session = next
    phaseEnded(finished, true, completedRounds, oldDeadline, oldTotal)
    return true
  }
  function refreshDisplay() {
    display.stop()
    now = Date.now()
    if (!session.running || !displayActive) return
    var left = remainingNow()
    if (left <= 0) { finish(); return }
    display.interval = Math.max(20, left % 1000 || 1000)
    display.restart()
  }
  // One alarm runs while closed. Only a visible display wakes per second.
  Timer {
    id: alarm
    objectName: "focusDeadlineAlarm"
    // A relative Qt timer can wake before the deadline if wall time rewinds.
    onTriggered: if (!root.finish()) root.armAlarm()
  }
  Timer { id: display; onTriggered: root.refreshDisplay() }
}
