import QtQuick
import QtTest
import "../.." as Notch

Item {
  Notch.PanelOwnership { id: panel }

  TestCase {
    name: "PanelOwnership"
    function init() {
      panel.targets = ["DP-1", "eDP-1"]
      panel.focused = "eDP-1"
      panel.pinned = false
      panel.hoverScreen = ""
    }

    function test_close_releases_hover_and_pin() {
      verify(panel.enterHover("eDP-1", false))
      panel.close()
      compare(panel.owner, "")
      verify(panel.enterHover("DP-1", false))
      panel.pinAt("DP-1")
      panel.close()
      compare(panel.owner, "")
      compare(panel.pinned, false)
      compare(panel.hoverScreen, "")
    }

    function test_hover_handoff_ignores_old_windows_delayed_leave() {
      verify(panel.enterHover("eDP-1", false))
      compare(panel.owner, "eDP-1")
      verify(panel.enterHover("DP-1", false))
      compare(panel.owner, "DP-1")
      panel.leaveHover("eDP-1")
      compare(panel.owner, "DP-1")
      panel.leaveHover("DP-1")
      compare(panel.owner, "")
    }

    function test_only_explicit_selection_transfers_pinned_owner() {
      panel.pinned = true  // IPC/keyboard opening follows focused screen.
      compare(panel.owner, "eDP-1")
      panel.focused = "DP-1"
      verify(!panel.enterHover("DP-1", false))
      compare(panel.owner, "eDP-1")
      panel.pinAt("DP-1")  // e.g. a click on that screen's corner.
      compare(panel.owner, "DP-1")
      panel.pinned = false
      compare(panel.owner, "")
    }

    function test_monitor_changes_fall_back_without_reviving_stale_hover() {
      verify(panel.enterHover("eDP-1", false))
      verify(!panel.enterHover("DP-1", true))
      panel.targets = ["DP-1"]
      compare(panel.owner, "")
      panel.targets = ["DP-1", "eDP-1"]
      compare(panel.owner, "")
      panel.pinAt("eDP-1")
      panel.targets = ["DP-1"]
      compare(panel.owner, "DP-1")
      panel.targets = ["DP-1", "eDP-1"]
      compare(panel.owner, "DP-1")
      panel.pinned = false
      compare(panel.owner, "")
    }

    function test_ipc_pins_hover_before_focused_monitor_and_respects_target_filter() {
      verify(panel.enterHover("DP-1", false))
      panel.pinned = true
      compare(panel.owner, "DP-1")
      panel.leaveHover("DP-1")
      compare(panel.owner, "DP-1")
      panel.targets = ["eDP-1"]
      panel.pinAt("DP-1")
      compare(panel.owner, "eDP-1")
      verify(!panel.enterHover("DP-1", false))
      panel.targets = []
      compare(panel.owner, "")
    }
  }
}
