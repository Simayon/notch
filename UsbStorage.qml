import QtQuick
import Quickshell.Io
import "UsbStorageModel.js" as Storage

Item {
  id: root
  property bool watching: false
  property var previous: null
  property bool pending: false
  property var previousInput: null
  property bool pendingInput: false
  signal cue(string kind, double bytes)

  function refresh() {
    if (!watching) return
    if (snapshot.running) pending = true
    else snapshot.running = true
  }

  function refreshInput() {
    if (!watching) return
    if (inputSnapshot.running) pendingInput = true
    else inputSnapshot.running = true
  }

  onWatchingChanged: if (!watching) {
    previous = null
    previousInput = null
    pending = false
    pendingInput = false
    inputDebounce.stop()
    debounce.stop()
    retry.stop()
  } else {
    monitor.running = true
    refresh()
    refreshInput()
  }

  Process {
    id: monitor
    command: ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=block", "--subsystem-match=input"]
    onExited: if (root.watching) retry.restart()
    stdout: SplitParser {
      onRead: line => {
        if (!line.startsWith("UDEV")) return
        if (line.endsWith("(block)")) debounce.restart()
        else if (line.endsWith("(input)") && /\/event\d+\s/.test(line)) inputDebounce.restart()
      }
    }
  }
  Connections {
    target: root
    function onWatchingChanged() { if (!root.watching) monitor.running = false }
  }
  Timer {
    id: retry
    interval: 5000
    onTriggered: if (root.watching) {
      root.previous = null
      root.previousInput = null
      monitor.running = true
      root.refresh()
      root.refreshInput()
    }
  }
  Timer { id: debounce; interval: 220; onTriggered: root.refresh() }

  Timer { id: inputDebounce; interval: 220; onTriggered: root.refreshInput() }

  Process {
    id: inputSnapshot
    // Read only udev device metadata. Never open the input device nodes.
    command: ["udevadm", "info", "--export-db", "--subsystem-match=input", "--property-match=ID_BUS=usb"]
    stdout: StdioCollector { id: inputOutput; waitForEnd: true }
    onExited: code => {
      if (!root.watching) return
      var next = code === 0 ? Storage.inputs(inputOutput.text) : null
      var kind = Storage.inputTransition(root.previousInput, next)
      if (next) root.previousInput = next
      if (kind) root.cue(kind, 0)
      if (root.pendingInput) {
        root.pendingInput = false
        inputDebounce.restart()
      }
    }
  }

  Process {
    id: snapshot
    command: ["lsblk", "--json", "--nodeps", "--bytes", "--output", "KNAME,TYPE,TRAN,SIZE"]
    stdout: StdioCollector {
      id: snapshotOutput
      waitForEnd: true
    }
    onExited: code => {
      if (!root.watching) return
      var next = code === 0 ? Storage.drives(snapshotOutput.text) : null
      var event = Storage.transition(root.previous, next)
      if (next) root.previous = next
      if (event) root.cue(event.kind, event.bytes)
      if (root.pending) {
        root.pending = false
        debounce.restart()
      }
    }
  }
}
