import assert from "node:assert/strict"
import test from "node:test"
import fs from "node:fs"
import vm from "node:vm"

const qml = fs.readFileSync(new URL("../IslandWindow.qml", import.meta.url), "utf8")
const method = qml.match(/^  function openHoveredPeek\(\) \{[\s\S]*?^  \}/m)[0]

test("hover navigation remembers the original cue before panel ownership dismisses it", () => {
  for (const [peekReason, expected] of [["notification", "notifications"], ["agentWaiting", "home"]]) {
    const island = { peekReason, pages: ["home", "focus", "notifications"], page: "focus" }
    vm.runInNewContext(method + "\nopenHoveredPeek()", {
      island,
      requestHover() { island.peekReason = ""; return true }
    })
    assert.equal(island.page, expected)
  }
})

test("a refused hover cannot change the already-owned panel", () => {
  const island = { peekReason: "notification", pages: ["home", "notifications"], page: "home" }
  vm.runInNewContext(method + "\nopenHoveredPeek()", { island, requestHover: () => false })
  assert.equal(island.page, "home")
})
