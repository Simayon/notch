import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const notes = load("NotificationModel.js")
test("active and past cards from the same app are separate, in keyboard order", () => {
  const row = (key, live) => ({ key, live, app: "Mail", read: false })
  const groups = notes.sectionGroups([row("active1", true), row("active2", true)],
    [row("past1", false), row("past2", false)])
  assert.deepEqual(Array.from(groups, g => g.sectionTitle), ["nt_active", "nt_history"])
  assert.notEqual(groups[0].foldKey, groups[1].foldKey)
  assert.deepEqual(Array.from(notes.keyboardOrder(groups, {[groups[0].foldKey]: true}, [])),
    ["active1", "past1", "past2"])
  assert.deepEqual(Array.from(notes.sectionGroups([], [row("past1", false)]), g => g.sectionTitle), ["nt_history"])
})
