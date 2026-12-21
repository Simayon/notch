import assert from "node:assert/strict"
import read from "node:fs"
import test from "node:test"
import vm from "node:vm"

const qml = read.readFileSync(new URL("../IslandWindow.qml", import.meta.url), "utf8")

test("the panel spring preserves position and velocity when a close reverses", () => {
  const source = qml.match(/      function step\(dt, rate, distanceLimit, speedLimit\) \{([\s\S]+?)\n      \}/)[1]
  const axis = { position: 0, velocity: 0, goal: 330, get moving() { return this.position !== this.goal || !!this.velocity },
    settle() { axis.position = axis.goal; axis.velocity = 0 } }
  const context = vm.createContext(axis)
  const frame = new vm.Script(`(function (dt, rate, distanceLimit, speedLimit) {${source}})(1 / 60, 35, 0.35, 12)`)
  for (let i = 0; i < 8; i++) frame.runInContext(context)
  assert.ok(axis.position > 0 && axis.position < 330)
  assert.ok(axis.velocity > 0)
  const prior = axis.position
  axis.goal = 0
  assert.equal(axis.position, prior)
  frame.runInContext(context)
  for (let i = 0; i < 26; i++) frame.runInContext(context)
  assert.equal(axis.position, 0)
  assert.equal(axis.velocity, 0)
})

test("native glass settles sooner without overshooting or stopping above a pixel", () => {
  const source = qml.match(/      function step\(dt, rate, distanceLimit, speedLimit\) \{([\s\S]+?)\n      \}/)[1]
  function frames(refresh, rate, distance, speed, size) {
    const axis = { position: 0, velocity: 0, goal: size,
      get moving() { return this.position !== this.goal || !!this.velocity },
      settle() { axis.position = axis.goal; axis.velocity = 0 } }
    const frame = new vm.Script(`(function(dt, rate, distanceLimit, speedLimit){${source}})(${1 / refresh}, ${rate}, ${distance}, ${speed})`)
    const ctx = vm.createContext(axis)
    let count = 0
    while (axis.moving && count < 100) {
      const before = axis.position
      frame.runInContext(ctx)
      assert.ok(axis.position >= before && axis.position <= size)
      count++
    }
    assert.equal(axis.position, size)
    assert.equal(axis.velocity, 0)
    return count
  }
  for (const refresh of [60, 120, 144]) {
    for (const size of [130, 330, 620]) {
      const normal = frames(refresh, 35, 0.35, 12, size)
      const glass = frames(refresh, 35 * 1.45, 0.85, 46, size)
      assert.ok(glass <= normal * 0.75)
    }
  }
})

test("a closing lyrics card keeps its own origin without keeping its input open", () => {
  const source = qml.match(/readonly property bool lyricsBody: ([\s\S]+?)\n  onLyricsSurfaceChanged/)[1]
  const state = { mode: "closed", lyricsSurface: false, lyricsOrigin: true, morph: true, body: { width: 42, height: 15 } }
  const check = () => vm.runInNewContext(source, state)
  assert.equal(check(), true)
  state.morph = false
  assert.equal(check(), false)
  state.morph = true
  state.body.width = state.body.height = 0
  assert.equal(check(), false)
  state.mode = "open"
  state.body.width = 42
  assert.equal(check(), false)
  assert.match(qml, /id: islandZone\n    readonly property bool active: win.mode !== "closed"/)
  assert.match(qml, /id: lyricsPlayer\n[\s\S]+?enabled: shown\n[\s\S]+?width: Math.max\(0, win.playerWidth/)
})

test("passive lyric peeks do not build an expanded media player on close", () => {
  const expression = qml.match(/readonly property bool keepLyricsPlayer: ([\s\S]+?)\n  readonly property bool lyricStrip/)[1]
  const state = { lyricsPlayerVisible: false, morph: true, mode: "closed", lyricsOrigin: true,
    body: { resizing: true }, lyricsPlayerLoader: { item: null }, island: { hasMedia: true } }
  const retained = () => vm.runInNewContext(expression, state)
  assert.equal(retained(), false)
  state.lyricsPlayerLoader.item = {}
  assert.equal(retained(), true)
  state.body.resizing = false
  assert.equal(retained(), false)
  state.lyricsPlayerVisible = true
  assert.equal(retained(), true)
})
