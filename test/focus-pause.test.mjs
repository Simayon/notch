import { strict as assert } from "node:assert"
import test from "node:test"
import { load } from "./load.mjs"

const Focus = load("FocusModel.js")
const lengths = { focus: 25, break: 5, longBreak: 15, every: 4 }

test("pause at the exact start timestamp keeps a full, active Focus session", () => {
  const now = 10000
  const idle = Focus.create(lengths)
  assert.equal(Focus.active(idle), false)

  for (const running of [Focus.startFocus(idle, 35, now), Focus.toggle(idle, now)]) {
    const paused = Focus.toggle(running, now)
    assert.equal(paused.running, false)
    assert.equal(paused.leftMs, paused.totalMs)
    assert.equal(Focus.active(paused), true)
    assert.equal(Focus.startFocus(paused, 40, now), paused)
    assert.equal(Focus.startTest(paused, now), paused)
    assert.equal(Focus.resize(paused, { ...lengths, focus: 45 }), paused)
    assert.equal(Focus.remaining(paused, now + 90000), paused.totalMs)

    const resumed = Focus.toggle(paused, now + 90000)
    assert.equal(resumed.deadline, now + 90000 + paused.totalMs)
    assert.equal(Focus.active(resumed), true)
  }
})

test("recovering after a long sleep advances once and starts a fresh break", () => {
  const started = Focus.startFocus(Focus.create(lengths), 1, 10000)
  const wake = started.deadline + 12 * 60 * 60 * 1000
  assert.equal(Focus.finish(started, started.deadline - 1, lengths), started)

  const resting = Focus.finish(started, wake, lengths)
  assert.equal(resting.phase, "break")
  assert.equal(resting.rounds, 1)
  assert.ok(Focus.remaining(resting, wake) >= (lengths.break - 1) * 60000 + 59000)
  assert.equal(Focus.finish(resting, wake, lengths), resting)

  const idle = Focus.finish(resting, resting.deadline, lengths)
  assert.equal(idle.phase, "focus")
  assert.equal(Focus.active(idle), false)
  assert.equal(Focus.remaining(idle, idle.deadline), lengths.focus * 60000)
})
