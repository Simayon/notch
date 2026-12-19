import assert from "node:assert/strict"
import test from "node:test"
import { load, plain } from "./load.mjs"

const { cornerBox } = load("IslandGeometry.js")
const prefs = load("IslandSettings.js")
const box = (corner, edge, w = 46, h = 46) => plain(cornerBox(corner, edge, 1920, 1080, w, h, 9, 11, 32))

test("all four screen corners work regardless of the top bar", () => {
  assert.deepEqual(box("top-left", "top"), { x: 9, y: 43, width: 46, height: 46 })
  assert.deepEqual(box("top-right", "top"), { x: 1865, y: 43, width: 46, height: 46 })
  assert.deepEqual(box("bottom-left", "top"), { x: 9, y: 1023, width: 46, height: 46 })
  assert.deepEqual(box("bottom-right", "top"), { x: 1865, y: 1023, width: 46, height: 46 })
})

test("bottom-right panel expands up and left and only shares the matching bar edge", () => {
  const pill = box("bottom-right", "top")
  const panel = box("bottom-right", "top", 560, 410)
  assert.equal(pill.x + pill.width, panel.x + panel.width)
  assert.equal(pill.y + pill.height, panel.y + panel.height)
  assert.ok(panel.x < pill.x && panel.y < pill.y)
  assert.equal(box("bottom-right", "bottom").y, pill.y - 32)
  assert.equal(box("bottom-right", "right").x, pill.x - 32)
  assert.equal(box("bottom-right", "left").x, pill.x)
})

test("corners clamp large offsets without rewriting old setups", () => {
  assert.equal(cornerBox("top-left", "top", 100, 80, 60, 60, 95, 95, 32).x, 40)
  assert.equal(cornerBox("bottom-right", "right", 100, 80, 60, 60, 95, 95, 32).y, 0)
  assert.equal(prefs.normalize({}).cornerPosition, "auto")
  assert.equal(prefs.normalize({ cornerPosition: "bottom-right" }).cornerPosition, "bottom-right")
  assert.equal(prefs.normalize({ cornerPosition: "bad value" }).cornerPosition, "auto")
})

test("capacity label uses the selected axis and avoids the screen and bar edges", () => {
  const g = load("IslandGeometry.js")
  let b = g.cornerLabelBox(1865, 1023, 46, 46, 1920, 1080, 80, 28, 8, false, false)
  assert.equal(b.x, 1777)
  assert.equal(b.y, 1032)
  b = g.cornerLabelBox(1865, 1023, 46, 46, 1920, 1080, 80, 28, 8, true, false)
  assert.equal(b.x, 1840)
  assert.equal(b.y, 987)
  b = g.cornerLabelBox(9, 48, 46, 46, 1920, 1080, 80, 28, 8, true, true, 40)
  assert.equal(b.x, 0)
  assert.equal(b.y, 102)
})

test("only Sideways and Drop-down are offered and the old down preference migrates", () => {
  const settings = load("IslandSettings.js")
  assert.deepEqual(Array.from(settings.spec("cornerExpand").options), ["side", "list"])
  assert.equal(settings.normalize({cornerExpand: "down"}).cornerExpand, "list")
  assert.equal(settings.normalize({cornerExpand: "list"}).cornerExpand, "list")
  assert.equal(settings.normalize({cornerExpand: "side"}).cornerExpand, "side")
})

test("a fixed corner does not move the main clock panel or its resting face", () => {
  const g = load("IslandGeometry.js")
  assert.equal(g.panelAtCorner(true, "closed", "clock"), false)
  assert.equal(g.panelAtCorner(true, "open", "clock"), false)
  assert.equal(g.panelAtCorner(true, "open", "corner"), true)
  assert.equal(g.panelAtCorner(true, "peek", "clock"), true)
  assert.equal(g.panelAtCorner(false, "open", "corner"), false)
})
