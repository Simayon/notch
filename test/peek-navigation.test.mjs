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
      requestHover(initialPage) {
        assert.equal(initialPage, expected)
        island.page = initialPage
        island.peekReason = ""
        return true
      }
    })
    assert.equal(island.page, expected)
  }
})

test("a refused hover cannot change the already-owned panel", () => {
  const island = { peekReason: "notification", pages: ["home", "notifications"], page: "home" }
  vm.runInNewContext(method + "\nopenHoveredPeek()", { island, lyricsExpanded:false, requestHover: () => false })
  assert.equal(island.page, "home")
})

test("lyrics retain their anchor and width without changing the full panel's page", () => {
  const island = { peekReason: "lyrics", pages: ["home", "focus"], page: "focus" }
  for (const accepted of [true, false]) {
    const ctx = { island, lyricsExpanded: false, targetWidth: 280, lyricsPushActive: true,
      dismissDropletHover() { ctx.reset = true },
      requestHover() {
        assert.equal(ctx.lyricsExpanded, true)
        assert.equal(ctx.lyricsHoverWidth, 280)
        return accepted
      }
    }
    vm.runInNewContext(method + "\nopenHoveredPeek()", ctx)
    assert.equal(island.page, "focus")
    assert.equal(ctx.lyricsExpanded, accepted)
    assert.equal(!!ctx.reset, accepted)
  }
})
