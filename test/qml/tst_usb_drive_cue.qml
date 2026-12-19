import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 80
  height: 60

  Notch.UsbDriveCue { id: cue }

  TestCase {
    name: "UsbDriveCue"
    when: windowShown

    function test_reduced_motion_keeps_a_clear_static_icon() {
      cue.animate = false
      for (const kind of ["usbAdded", "usbRemoved"]) {
        cue.cue = kind
        compare(cue.visible, true)
        compare(cue.offset, 0)
        compare(cue.opacity, 1)
      }
      cue.cue = ""
      compare(cue.visible, false)
    }

    function test_connect_arrives_and_disconnect_leaves() {
      cue.animate = true
      cue.cue = "usbAdded"
      compare(cue.offset, cue.travel)
      tryCompare(cue, "offset", 0, 800)
      cue.cue = "usbRemoved"
      tryCompare(cue, "offset", cue.travel, 1000)
      compare(cue.opacity, 0)
      cue.cue = ""
    }
  }
}
