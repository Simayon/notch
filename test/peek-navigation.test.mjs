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
      island, lyricsExpanded:false,
      requestHover() { island.peekReason = ""; return true }
    })
    assert.equal(island.page, expected)
  }
})

test("a refused hover cannot change the already-owned panel", () => {
  const island = { peekReason: "notification", pages: ["home", "notifications"], page: "home" }
  vm.runInNewContext(method + "\nopenHoveredPeek()", { island, lyricsExpanded:false, requestHover: () => false })
  assert.equal(island.page, "home")
})

test("lyrics choose Home and keep their own anchor before the panel opens", () => {
  const island = { peekReason: "lyrics", pages:["home", "focus"], page:"focus" }
  const ctx = { island, lyricsExpanded:false, requestHover(){ assert.equal(ctx.lyricsExpanded,true); return true } }
  vm.runInNewContext(method + "\nopenHoveredPeek()", ctx)
  assert.equal(island.page,"home")
  assert.equal(ctx.lyricsExpanded,true)
})
