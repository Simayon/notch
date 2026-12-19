import QtQuick
import QtTest
import "../.." as Notch

Rectangle {
  width: 66
  height: 120
  color: "#151515"

  QtObject {
    id: model
    property bool animate: false
    property bool doNotDisturb: false
    property bool timerActive: false
    property bool timerRunning: true
    property int timerRemaining: 4
    property int timerTotal: 10
    property var focusFinish: null
    property bool agentsWaiting: false
    property int unread: 0
    property int activeDownloads: 0
    property bool hasMedia: false
    property string centerCueKind: ""
    property var cfg: ({focusFinish: "simple"})
    function timerRemainingAt(time) { return timerRemaining * 1000 }
    function tr(key) { return key }
  }

  Notch.LiquidLens {
    id: lens
    width: 58
    height: parent.height
    ringSize: 46
    crown: 0
    docked: true
    island: model
    surface: "#282828"
    countColor: "#f8f8f8"
    liquid: "#266aff"
  }

  TestCase {
    name: "FocusArtwork"
    when: windowShown

    function test_dnd_keeps_artwork_in_gray_data() {
      return [{ tag: "simple" }, { tag: "alarm-clock" }, { tag: "pomodoro" }]
    }

    function artworkPixels() {
      const image = grabImage(lens)
      let painted = 0
      let colored = 0
      // The artwork is below the 46px ring and above the numeric label.
      for (let y = 52; y < 96; y++) {
        for (let x = 12; x < 46; x++) {
          const red = image.red(x, y)
          const green = image.green(x, y)
          const blue = image.blue(x, y)
          if (Math.max(red, green, blue) > 38) painted++
          if (Math.max(red, green, blue) - Math.min(red, green, blue) > 3) colored++
        }
      }
      return { painted, colored }
    }

    function test_dnd_keeps_artwork_in_gray(row) {
      model.cfg = ({focusFinish: row.tag})
      model.timerActive = true
      tryVerify(() => artworkPixels().colored > 20)
      model.doNotDisturb = true
      tryVerify(() => {
        const pixels = artworkPixels()
        return pixels.painted > 20 && pixels.colored === 0
      })
      compare(lens.countdown, "0:04")
      model.timerActive = false
      model.doNotDisturb = false
    }
  }
}
