import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const media = load("IslandModel.js")
const glance = load("CornerGlanceModel.js")

test("Now Playing off ignores even an active player and restores the unread face", () => {
  const playing = { isPlaying: true, trackTitle: "Test track" }
  const paused = { isPlaying: false, trackTitle: "Older track" }
  assert.equal(media.pickPlayer([paused, playing], true), playing)
  const disabled = media.pickPlayer([paused, playing], false)
  assert.equal(disabled, null)
  assert.equal(glance.centerKind("now-playing", "", false, 0, 3, !!disabled, false), "unread")
  assert.equal(media.pickPlayer([paused], true), paused)
})
