import assert from "node:assert/strict"
import test from "node:test"
import fs from "node:fs"
import vm from "node:vm"

const window = fs.readFileSync(new URL("../IslandWindow.qml", import.meta.url), "utf8")
const service = fs.readFileSync(new URL("../Service.qml", import.meta.url), "utf8")
const view = fs.readFileSync(new URL("../OpenView.qml", import.meta.url), "utf8")

test("a fading corner pill stays at its screen corner during clock hover", () => {
  const expression = window.match(/readonly property real dock: ([^\n]+)/)[1]
  const position = (corner, cornerStrip, opacity) => vm.runInNewContext(expression, { win: { corner, cornerStrip }, opacity })
  assert.equal(position(true, true, 1), 1)
  assert.equal(position(true, false, 0.75), 1)
  assert.equal(position(true, false, 0), 0)
  assert.equal(position(false, false, 0.75), 0)
})

test("opening from a corner selects its page before any animation gets seeded", () => {
  const method = service.match(/^  function openOn\(name, screen, anchor\) \{[\s\S]*?^  \}/m)[0]
  const events = []
  const state = { pages: ["home", "notifications"], page: "home", pinned: false,
    showPage(page) { state.page = page; events.push(page) },
    cornerPanelRequested() { events.push("seed:" + state.page) },
    ownership: { pinAt() { events.push("open:" + state.page) } } }
  vm.runInNewContext(method + '\nopenOn("notifications", "eDP-1", "corner")', state)
  assert.deepEqual(events, ["notifications", "seed:notifications", "open:notifications"])
})

test("the outgoing view retains its page when the owner's default is restored", () => {
  assert.match(view, /property string page: "home"/)
  assert.match(view, /when: root.shown && root.island.isOpen[\s\S]+?value: root.island.page[\s\S]+?restoreMode: Binding.RestoreNone/)
  assert.match(window, /item: !lyricPill.enabled \|\| lyricPill.triangularMask/)
})
