import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire

Item {
  id: levels
  required property var island
  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: levels.sink ? [levels.sink] : [] }
  readonly property var audio: sink?.audio ?? null
  readonly property int volume: audio ? Math.round(audio.volume * 100) : -1
  readonly property bool muted: !!audio?.muted
  property string device: ""
  property int maximum: 0
  property int brightness: -1
  property int pending: -1

  function setVolume(value) {
    if (!audio) return
    const gain = Math.max(0, Math.min(100, value)) / 100
    audio.volume = gain
    if (audio.muted !== (gain === 0)) audio.muted = gain === 0
  }

  function feedback(icon, value) {
    if (island.osdLive && !island.isOpen && (icon === "brightness" || !island.cornerVolumeVisible) && value >= 0)
      island.showOsd(JSON.stringify({icon: icon, value: value}))
  }
  Timer { id: ready; running: true; interval: 1200 }
  onVolumeChanged: if (!ready.running) feedback(muted ? "mute" : "", volume)
  onMutedChanged: if (!ready.running) feedback(muted ? "mute" : "", volume)

  Process {
    running: true
    command: ["omarchy-hw-display"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (/^[\w.:-]+$/.test(text.trim())) levels.device = text.trim()
    }
  }
  FileView {
    path: levels.device ? "/sys/class/backlight/" + levels.device + "/max_brightness" : ""
    preload: true
    blockLoading: false
    onLoaded: levels.maximum = Number(text().trim())
  }
  FileView {
    id: backlight
    path: levels.maximum > 0 ? "/sys/class/backlight/" + levels.device + "/brightness" : ""
    preload: true
    blockLoading: false
    watchChanges: levels.relevant
    onFileChanged: if (!writer.running && levels.pending < 0) reload()
    onLoaded: {
      const value = Math.round(Number(text().trim()) * 100 / levels.maximum)
      if (levels.brightness >= 0 && levels.brightness !== value) levels.feedback("brightness", value)
      levels.brightness = value
    }
  }
  // Keep the responsive fallback until backlight change events are verified
  // on supported drivers. A FileView notification can refresh even sooner.
  readonly property bool relevant: maximum > 0 && (island.osdLive || island.isOpen)
  Timer {
    running: levels.relevant
    interval: 220
    triggeredOnStart: true
    repeat: true
    onTriggered: if (!writer.running && levels.pending < 0) backlight.reload()
  }
  function setBrightness(value) {
    if (!device || maximum <= 0) return
    pending = Math.max(5, Math.min(100, Math.round(value)))
    if (!flush.running) flush.start()
  }
  Timer {
    id: flush
    interval: 24
    onTriggered: {
      if (writer.running || levels.pending < 0) return
      writer.command = ["brightnessctl", "-q", "-d", levels.device, "set", levels.pending + "%"]
      levels.pending = -1
      writer.running = true
    }
  }
  Process {
    id: writer
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim()) console.warn("Notch brightness:", text.trim())
    }
    onExited: {
      if (levels.pending >= 0) flush.restart()
      else backlight.reload()
    }
  }
}
