import QtQuick
import Quickshell.Io
import "UsbStorageModel.js" as Storage

Item {
  id: root
  property bool watching: false
  property var previous: null
  property bool pending: false
  signal cue(string kind)

  function refresh() {
    if (!watching) return
    if (snapshot.running) pending = true
    else snapshot.running = true
  }

  onWatchingChanged: if (!watching) {
    previous = null
    pending = false
    debounce.stop()
    retry.stop()
  } else {
    monitor.running = true
    refresh()
  }

  Process {
    id: monitor
    command: ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=block"]
    onExited: if (root.watching) retry.restart()
    stdout: SplitParser {
      onRead: line => { if (line.startsWith("UDEV")) debounce.restart() }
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
      monitor.running = true
      root.refresh()
    }
  }
  Timer { id: debounce; interval: 220; onTriggered: root.refresh() }

  Process {
    id: snapshot
    command: ["lsblk", "--json", "--nodeps", "--output", "KNAME,TYPE,TRAN"]
    stdout: StdioCollector {
      id: snapshotOutput
      waitForEnd: true
    }
    onExited: code => {
      if (!root.watching) return
      var next = code === 0 ? Storage.drives(snapshotOutput.text) : null
      var kind = Storage.transition(root.previous, next)
      if (next) root.previous = next
      if (kind) root.cue(kind)
      if (root.pending) {
        root.pending = false
        debounce.restart()
      }
    }
  }
}
