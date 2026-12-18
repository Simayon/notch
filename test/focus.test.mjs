import test from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "./load.mjs"

const model = load("FocusModel.js")
const lengths = { focus: 25, break: 5, longBreak: 15, every: 4 }

test("selected duration is used by the first running deadline", () => {
  const initial = model.create(lengths)
  const started = plain(model.startFocus(initial, 35, 1000))
  assert.equal(started.running, true)
  assert.equal(started.totalMs, 35 * 60_000)
  assert.equal(started.leftMs, 35 * 60_000)
  assert.equal(started.deadline, 1000 + 35 * 60_000)
  assert.equal(model.remaining(started, 1000), 35 * 60_000)
})

test("a focus duration can start only once and must be in range", () => {
  const initial = model.create(lengths)
  assert.equal(model.startFocus(initial, 4, 0), initial)
  assert.equal(model.startFocus(initial, 121, 0), initial)
  assert.equal(model.startFocus(initial, 35.5, 0), initial)
  const started = model.startFocus(initial, 35, 0)
  assert.equal(model.startFocus(started, 40, 10), started)
})

test("chosen focus length leaves the existing break cycle intact", () => {
  const started = model.startFocus(model.create(lengths), 35, 1000)
  const next = plain(model.advance(started, 35 * 60_000 + 1000, lengths))
  assert.equal(next.phase, "break")
  assert.equal(next.totalMs, 5 * 60_000)
  assert.equal(next.rounds, 1)
})
