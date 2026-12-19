import QtQuick
import QtTest
import "../.." as Notch

Item {
  width: 200
  height: 100

  Notch.AgentHat { id: hat; size: 36; x: 60; y: 30 }

  TestCase {
    name: "AgentHat"
    when: windowShown
    function test_angel_ring_and_motion_policy() {
      hat.styleChoice = "angel-ring"
      hat.agent = "codex"
      compare(hat.kind, "angel-ring")
      hat.agent = "claude"
      compare(hat.kind, "angel-ring")
      hat.levitating = true
      hat.animate = true
      verify(hat.spinning)
      tryVerify(() => hat.phase > 0)
      hat.animate = false
      verify(!hat.spinning)
      compare(hat.bob, 0)
      hat.animate = true
      hat.muted = true
      verify(!hat.spinning)
      hat.styleChoice = "agent"
      hat.muted = false
      hat.levitating = false
    }
    function test_tilts_northwest_and_keeps_its_footprint() {
      const shape = findChild(hat, "northwestHat")
      compare(shape.rotation, -45)
      const variants = {
        Codex: "top-hat", claude: "wizard", gemini: "beanie",
        aider: "bucket", cursor: "cap", opencode: "beret", other: "fedora"
      }
      for (const agent in variants) {
        hat.agent = agent
        compare(hat.kind, variants[agent])
        compare(hat.width, 36)
        compare(hat.height, 36)
      }
      hat.muted = true
      compare(hat.kind, "fedora")
    }
  }
}
