import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const notes = load("NotificationModel.js")
test("Mark All Read clears active cards without altering or adding history", () => {
  const old = { key: "past", live: false, read: false }
  const active = { key: "active", live: true, read: false }
  assert.deepEqual(Array.from(notes.afterInboxAction([active, old], false)), [old])
  assert.equal(active.live, true)
})

test("Close All archives live cards as read without keeping live actions", () => {
  const old = { key: "past", live: false, read: false }
  const active = { key: "active", live: true, read: false, image: "image://qsimage/1",
    actions: [{id: "open"}], execArgv: ["test"], reply: true, hasProgress: true }
  const [closed, past] = notes.afterInboxAction([active, old], true)
  assert.equal(past, old)
  assert.equal(closed.key, "active")
  assert.equal(closed.read, true)
  assert.equal(closed.live, false)
  assert.equal(closed.image, "")
  assert.equal(closed.actions.length, 0)
  assert.equal(closed.reply, false)
  assert.equal(closed.execArgv, null)
  assert.equal(closed.hasProgress, false)
  assert.equal(active.actions.length, 1)
})
