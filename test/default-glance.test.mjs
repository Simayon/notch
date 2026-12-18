import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const { centerKind } = load("CornerGlanceModel.js")
const face = (preference, { cue = "", done = false, downloads = 0, unread = 0, media = false, timer = false } = {}) =>
  centerKind(preference, cue, done, downloads, unread, media, timer)

test("Rings pin each glance and fall back to unread when its data disappears", () => {
  const all = { downloads: 3, unread: 2, media: true, timer: true }
  assert.equal(face("auto", all), "downloads")
  assert.equal(face("unread", all), "unread")
  assert.equal(face("now-playing", all), "media")
  assert.equal(face("focus-timer", all), "timer")
  assert.equal(face("now-playing", { ...all, media: false }), "unread")
  assert.equal(face("focus-timer", { ...all, timer: false }), "unread")
  assert.equal(face("auto", { media: true, timer: true }), "timer")
})

test("Rings render each active cue ahead of the pin and restore the pin when cleared", () => {
  const pinned = { media: true }
  for (const [cue, expected] of [
    ["batteryCritical", "warning"], ["batteryLow", "warning"],
    ["downloadComplete", "done"], ["agentWaiting", "agent"], ["focusComplete", "done"]
  ]) assert.equal(face("now-playing", { ...pinned, cue, done: true }), expected)
  assert.equal(face("now-playing", { ...pinned, cue: "focusComplete" }), "media")
  assert.equal(face("now-playing", pinned), "media")
})
