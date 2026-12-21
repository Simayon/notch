import assert from "node:assert/strict"
import read from "node:fs"
import test from "node:test"
import vm from "node:vm"

const qml = read.readFileSync(new URL("../IslandWindow.qml", import.meta.url), "utf8")

test("the panel spring preserves position and velocity when a close reverses", () => {
  const source = qml.match(/      function step\(dt, rate\) \{([\s\S]+?)\n      \}/)[1]
  const axis = { position: 0, velocity: 0, goal: 330, get moving() { return this.position !== this.goal || !!this.velocity },
    settle() { axis.position = axis.goal; axis.velocity = 0 } }
  const context = vm.createContext(axis)
  const frame = new vm.Script(`(function (dt, rate) {${source}})(1 / 60, 35)`)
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
