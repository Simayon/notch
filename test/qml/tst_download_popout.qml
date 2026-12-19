import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 230
  height: 70

  Notch.DownloadPopout {
    id: popout
    width: implicitWidth
    text: "Download complete"
  }

  TestCase {
    name: "DownloadPopout"
    when: windowShown

    function test_label_respects_setting_quiet_and_cue_lifetime() {
      popout.cue = "downloadComplete"
      compare(popout.visible, false)
      popout.available = true
      compare(popout.visible, true)
      popout.available = false
      compare(popout.visible, false)
      popout.cue = ""
      popout.available = true
      compare(popout.visible, false)
      popout.cue = "batteryCritical"
      compare(popout.visible, false)
      popout.cue = "downloadComplete"
      compare(popout.visible, true)
      popout.cue = ""
      compare(popout.visible, false)
    }
  }
}
