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

test("archived cards still honor transient and history retention rules", () => {
  const now = Date.UTC(2026, 11, 21)
  const active = (key, time, transient = false) => ({ key, live: true, time, transient, image: "" })
  const rows = notes.afterInboxAction([
    active("private-transient", now, true),
    active("normal", now - 1000),
    active("expired", now - notes.RETENTION_MS - 1)
  ], true)
  assert.deepEqual(Array.from(notes.prune(rows, 10, now), row => row.key), ["normal"])
})


test("splitting Active and History preserves original rows and order", () => {
  const a = { key: "a", live: true }
  const b = { key: "b", live: false }
  const c = { key: "c", live: true }
  const d = { key: "d" }
  const rows = [a, b, c, d]
  const sections = notes.inboxSections(rows)
  assert.deepEqual(Array.from(sections.live), [a, c])
  assert.deepEqual(Array.from(sections.history), [b, d])
  assert.equal(sections.live[0], a)
  assert.equal(sections.history[1], d)
  assert.deepEqual(rows, [a, b, c, d])
  assert.equal(notes.inboxSections([]).live.length, 0)
})
