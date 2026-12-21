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
  assert.equal(g.panelAtCorner(true, true, "closed", "clock"), false)
  assert.equal(g.panelAtCorner(true, true, "open", "clock"), false)
  assert.equal(g.panelAtCorner(true, true, "open", "corner"), true)
  assert.equal(g.panelAtCorner(true, false, "open", "corner"), true)
  assert.equal(g.panelAtCorner(true, false, "open", "clock"), false)
  assert.equal(g.panelAtCorner(true, true, "peek", "clock"), true)
  assert.equal(g.panelAtCorner(true, false, "peek", "clock"), false)
  assert.equal(g.panelAtCorner(false, false, "open", "corner"), false)
})

test("corner lyrics leave room for the droplet while the card grows in place", () => {
  const g = load("IslandGeometry.js")
  for (const corner of ["top-left", "top-right", "bottom-left", "bottom-right"]) {
    const left = corner.endsWith("left"), bottom = corner.startsWith("bottom")
    for (const stack of [false,true]) {
      const pill = g.cornerBox(corner, "top", 1920, 1080, 110, 144, 9, 12 + (stack ? 335 : 0), 35)
      const small = g.lyricsNextToCorner(pill,1920,1080,220,44,10,left,bottom,stack,420)
      const large = g.lyricsNextToCorner(pill,1920,1080,420,325,10,left,bottom,stack,420)
      for (const [r,w,h] of [[small,220,44],[large,420,325]]) {
        const overlaps = r.x < pill.x+pill.width && r.x+w > pill.x && r.y < pill.y+pill.height && r.y+h > pill.y
        assert.equal(overlaps, false)
        assert.ok(r.y >= 0 && r.y+h <= 1080)
        if (stack) {
          assert.equal(bottom ? r.y - (pill.y + pill.height) : pill.y - (r.y + h), 10)
          assert.equal(left ? r.x : r.x+w, left ? pill.x : pill.x+pill.width)
        }
      }
      assert.ok(small.x >= large.x && small.x+220 <= large.x+420)
      assert.ok(small.y >= large.y && small.y+44 <= large.y+325)
    }
  }
})

test("lyrics next to the top clock do not cover its resting pill", () => {
  const g = load("IslandGeometry.js")
  const small = g.lyricsNextToClock("top",1920,740,960,120,44,220,44,10,false,420,9)
  const large = g.lyricsNextToClock("top",1920,740,960,120,44,420,320,10,false,420,9)
  assert.equal(small.x, large.x)
  assert.equal(small.y, large.y)
  assert.ok(small.x > 1020)
})

test("corner menus stay centered on the original slots through the volume morph", () => {
  const { cornerMorphOffset } = load("IslandGeometry.js")
  for (const corner of ["top-left", "top-right", "bottom-left", "bottom-right"]) {
    const base = box(corner, "top", 46, 128)
    for (const [growX, growY] of [[0,0], [0,18], [0,36], [24,12]]) {
      const morph = box(corner, "top", 46 + growX, 128 + growY)
      assert.equal(morph.x + morph.width / 2 + cornerMorphOffset(growX, corner.endsWith("right")),
        base.x + base.width / 2)
      assert.equal(morph.y + morph.height / 2 + cornerMorphOffset(growY, corner.startsWith("bottom")),
        base.y + base.height / 2)
    }
  }
})

test("lyrics-on-top keeps a fixed top and reserves room for either interaction", () => {
  const { lyricsPushTop } = load("IslandGeometry.js")
  assert.equal(prefs.normalize({cornerLyrics: "lyrics-top"}).cornerLyrics, "lyrics-top")
  assert.equal(prefs.normalize({cornerLyrics: "above"}).cornerLyrics, "above")
  for (const [fromBottom, expectedTop] of [[false, 40], [true, 810]]) {
    const y = lyricsPushTop(40, 1060, fromBottom, 176, 48, 66, 174, 10)
    assert.equal(y, expectedTop)
    const compactDropletY = y + 38 + 10
    const expandedDropletY = y + 152 + 10
    assert.equal(expandedDropletY - compactDropletY, 114)
    assert.ok(expandedDropletY + 48 <= 1060)
    assert.ok(compactDropletY + 174 <= 1060)
  }
})

test("long stacked lyrics cannot push the corner menu past an inset or bottom bar", () => {
  const { lyricsPushedDropletY } = load("IslandGeometry.js")
  const top = 40, gap = 10, menu = 174
  for (const bottom of [580, 545]) {
    assert.equal(lyricsPushedDropletY(top, bottom, 40, 55, gap, menu), 105)
    assert.equal(lyricsPushedDropletY(top, bottom, 330, 110, gap, menu) + menu, bottom)
  }
})
test("a levitating hat makes room without pushing the droplet off-screen", () => {
  const { lowerCornerForHat } = load("IslandGeometry.js")
  assert.equal(lowerCornerForHat(44, 46, 1080, 24, 0), 68)
  assert.equal(lowerCornerForHat(1010, 46, 1080, 24, 0), 1034)
  assert.equal(lowerCornerForHat(1005, 46, 1080, 24, 24), 1010)
  assert.equal(lowerCornerForHat(1010, 46, 1080, 0, 0), 1010)
  assert.equal(prefs.normalize({agentHatStyle:"angel-ring"}).agentHatStyle, "angel-ring")
  assert.equal(prefs.normalize({}).agentHatStyle, "agent")
})

test("corner panel grows inwards from the actual pill in all four corners", () => {
  const g = load("IslandGeometry.js")
  for (const edge of ["top", "bottom"]) {
    for (const corner of ["top-left", "top-right", "bottom-left", "bottom-right"]) {
      const left = corner.endsWith("-left"), bottom = corner.startsWith("bottom-")
      const pill = g.cornerBox(corner, edge, 1920, 1080, 52, 56, 13, 18, 35)
      const first = g.cornerPanelBox(pill, left, bottom, 1920, 1080, 52, 56)
      const expanded = g.cornerPanelBox(pill, left, bottom, 1920, 1080, 420, 300)
      assert.equal(first.x, pill.x)
      assert.equal(first.y, pill.y)
      assert.equal(left ? expanded.x : expanded.x + expanded.width, left ? pill.x : pill.x + pill.width)
      assert.equal(bottom ? expanded.y + expanded.height : expanded.y, bottom ? pill.y + pill.height : pill.y)
    }
  }
})

test("detached lyrics and corner panels keep the top clock notch visible", () => {
  const idle = load("IslandIdle.js")
  for (const mode of ["open", "peek"]) {
    assert.equal(idle.look("notch", idle.clockIdleMode(mode, true), false, false, false, false), "notch")
    assert.equal(idle.look("notch", idle.clockIdleMode(mode, false), false, false, false, false), "none")
    assert.equal(idle.look("off", idle.clockIdleMode(mode, true), false, false, false, false), "none")
    assert.equal(idle.look("notch", idle.clockIdleMode(mode, true), true, false, false, false), "none")
  }
})
