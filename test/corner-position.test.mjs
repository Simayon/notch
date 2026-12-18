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
