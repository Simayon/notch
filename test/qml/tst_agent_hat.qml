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
