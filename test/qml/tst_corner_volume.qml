import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 360
  height: 230

  QtObject {
    id: island
    property var levels: QtObject {
      property int volume: 48
      property bool muted: false
      function setVolume(value) { volume = value; muted = value === 0 }
    }
    function tr(key) { return key }
  }

  Notch.CornerVolume {
    id: control
    vertical: true
    nearBottom: true
    width: vertical ? 66 : 222
    height: vertical ? 174 : 54
    island: island
    animate: false
  }

  SignalSpy { id: back; target: control; signalName: "back" }

  TestCase {
    name: "CornerVolume"
    when: windowShown
    function init() {
      control.vertical = true
      control.nearBottom = true
      control.nearLeft = false
      island.levels.volume = 48
      island.levels.muted = false
      back.clear()
    }

    function test_dropdown_drag_tracks_volume_and_back_keeps_value() {
      const meter = findChild(control, "cornerVolumeMeter")
      const button = findChild(control, "cornerVolumeBack")
      verify(button.y > meter.y)
      mousePress(meter, meter.width / 2, meter.height * 0.7)
      verify(control.dragging)
      mouseMove(meter, meter.width / 2, meter.height * 0.25)
      mouseRelease(meter, meter.width / 2, meter.height * 0.25)
      verify(!control.dragging)
      verify(island.levels.volume > 65 && island.levels.volume < 85)
      const before = island.levels.volume
      mouseClick(button)
      compare(back.count, 1)
      compare(island.levels.volume, before)
    }

    function test_low_fill_keeps_the_tracks_rounded_outline() {
      for (const vertical of [true, false]) {
        control.vertical = vertical
        const meter = findChild(control, "cornerVolumeMeter")
        const fill = findChild(meter, "levelMeterFill")
        island.levels.volume = 6
        tryCompare(fill, "fraction", 0.06)
        compare(fill.width, meter.width)
        compare(fill.height, meter.height)
        compare(fill.radius, meter.background.radius)
        verify(fill.visible)
        island.levels.volume = 0
        tryCompare(fill, "visible", false)
        island.levels.volume = 100
        tryCompare(fill, "fraction", 1)
        verify(fill.visible)
      }
    }

    function test_sideways_respects_anchor_and_mute() {
      control.vertical = false
      control.nearLeft = true
      island.levels.muted = true
      const meter = findChild(control, "cornerVolumeMeter")
      const button = findChild(control, "cornerVolumeBack")
      verify(button.x < meter.x)
      tryCompare(meter, "value", 0)
      mouseClick(meter, meter.width * 0.6, meter.height / 2)
      verify(island.levels.volume > 50 && island.levels.volume < 70)
      verify(!island.levels.muted)
    }
  }
}
