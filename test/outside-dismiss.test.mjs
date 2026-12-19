import assert from "node:assert/strict"
import test from "node:test"
import fs from "node:fs"
import vm from "node:vm"

const qml = fs.readFileSync(new URL("../IslandWindow.qml", import.meta.url), "utf8")
const grab = qml.match(/^  HyprlandFocusGrab \{([\s\S]*?)^  \}/m)[1]
const active = grab.match(/^    active: (.+)$/m)[1]
const dismissed = grab.match(/^    onCleared: (.+)$/m)[1]

test("only the pinned or edited panel or standalone volume slider grabs outside clicks", () => {
  const win = { expanded: false, cornerVolumeOpen: false, island: { isOpen: false, pinned: false, wantsKeyboard: false } }
  const grabs = () => vm.runInNewContext(active, {win})
  assert.equal(grabs(), false)
  win.expanded = win.island.isOpen = true
  assert.equal(grabs(), false)
  win.island.pinned = true
  assert.equal(grabs(), true)
  win.island.pinned = false
  win.island.wantsKeyboard = true
  assert.equal(grabs(), true)
  win.expanded = false
  win.cornerVolumeOpen = true
  assert.equal(grabs(), false)
  win.island.isOpen = false
  assert.equal(grabs(), true)
})

test("outside dismissal uses the shared close path", () => {
  let closes = 0
  vm.runInNewContext(dismissed, {win: {island: {closePanel() { closes++ }}}})
  assert.equal(closes, 1)
})
