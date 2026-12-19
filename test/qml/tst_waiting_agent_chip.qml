import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 360
  height: 100
  QtObject {
    id: island
    property var waitingAgents: []
    function tr(key, arg) { return key === "agentWaiting" ? arg + " needs input" : arg + " agents need input" }
  }
  Notch.WaitingAgentChip {
    id: chip
    island: island
    available: true
    animate: false
    width: implicitWidth
  }
  SignalSpy { id: clicks; target: chip; signalName: "activated" }

  TestCase {
    name: "WaitingAgentChip"
    when: windowShown
    function init() {
      chip.available = true
      clicks.clear()
      island.waitingAgents = []
    }
    function test_single_agent_names_it_and_routes_jump() {
      island.waitingAgents = [{agent: "codex", label: "", observedWindow: "0xabc"}]
      tryCompare(chip, "visible", true)
      compare(chip.label, "Codex needs input")
      verify(chip.canJump)
      mouseClick(chip)
      compare(clicks.count, 1)
      compare(clicks.signalArguments[0][0].agent, "codex")
    }
    function test_multiple_agents_route_to_list_and_clear_without_layout_change() {
      island.waitingAgents = [{agent: "claude"}, {agent: "codex"}]
      tryCompare(chip, "visible", true)
      compare(chip.label, "2 agents need input")
      verify(!chip.canJump)
      mouseClick(chip)
      compare(clicks.count, 1)
      compare(clicks.signalArguments[0][0], null)
      island.waitingAgents = []
      tryCompare(chip, "visible", false)
    }
  }
}
