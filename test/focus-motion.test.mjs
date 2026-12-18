import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"
const motion = load("FocusMotion.js")

test("the opening is anchored and returns to equilibrium with limited overshoot", () => {
  assert.equal(motion.opening(0), 0)
  assert.equal(motion.opening(1), 1)
  const start = motion.lowerHalf(23, 33, 0, 1)
  for (const t of [0.25, 0.5, 0.75, 1]) {
    const extension = motion.opening(t)
    const next = motion.lowerHalf(23, 33, extension, 0.4)
    assert.ok(extension >= 0 && extension < 1.03)
    assert.deepEqual(next.slice(0, 2), start.slice(0, 2))
    assert.ok(Math.abs(next[17] - (46 + 33 * extension)) < 1e-9)
  }
})

test("the neck thins before releasing one lobe and the attachment recoils", () => {
  assert.equal(motion.completion(0).fill, 1)
  assert.equal(motion.completion(0.32).stretch, 1)
  const pinch = motion.completion(motion.release)
  assert.ok(pinch.neck < 0.01)
  assert.equal(pinch.stretch, 0.62)
  assert.equal(motion.completion(1).stretch, 0)
})

test("the detached drop accelerates, preserves its airborne volume and rests at impact", () => {
  const first = motion.detached(0.04, 6, 25, false)
  const second = motion.detached(0.08, 6, 25, false)
  assert.ok(first.airborne && second.airborne)
  assert.ok(Math.abs(second.travel / first.travel - 4) < 1e-9)
  assert.ok(Math.abs(second.rx ** 2 * second.ry - 216) < 1e-8)
  const landed = motion.detached(second.hit + 0.02, 6, 25, false)
  assert.equal(landed.travel, 25)
  assert.equal(landed.bounce, 0)
  assert.ok(landed.ry < 6)
})

test("a landing compresses and broadens the pendant, then it rebounds and settles", () => {
  const rest = motion.bodyResponse(-1)
  const hit = motion.bodyResponse(66)
  const rebound = motion.bodyResponse(185)
  assert.equal(rest.depth, 1)
  assert.ok(hit.depth < 0.90 && hit.width > 1.05 && hit.neck < 1)
  assert.ok(rebound.depth > 1 && rebound.width < 1)
  assert.equal(motion.bodyResponse(450).width, 1)
  assert.ok(Math.abs(hit.depth * hit.width * hit.width - 1) < 1e-9)
  const shape = motion.lowerHalf(23, 40, 1, 1)
  assert.ok(shape[4] < shape[10] / 3)
})

test("the same contour carries the descending tip while the flanks gather", () => {
  const circle = motion.lowerHalf(23, 46, 0, 1)
  const slight = motion.lowerHalf(23, 46, 0.001, 1)
  const halfway = motion.lowerHalf(23, 46, 0.5, 1)
  const long = motion.lowerHalf(23, 46, 1, 1)
  assert.ok(slight.every((v, i) => Math.abs(v - circle[i]) < 0.05))
  assert.deepEqual(long.slice(0, 2), circle.slice(0, 2))
  assert.equal(halfway[17], 69)
  assert.equal(long[17], 92)
  assert.ok(halfway[4] > (circle[4] + long[4]) / 2)
})

test("simple uses a short rounded contour and a direct completion", () => {
  const calm = motion.lowerHalf(23, 25, 1, 1, 1, true)
  const animated = motion.lowerHalf(23, 46, 1, 1, 1, false)
  assert.equal(calm[17], 71)
  assert.ok(calm[4] > animated[4] * 3)
  assert.ok(motion.finishTime("simple") < motion.finishTime("splash"))
})

test("clock makes a full turn with a damped shake; tomato bounces and both fade", () => {
  const start = motion.iconFinish("alarm-clock", 0)
  const ringing = motion.iconFinish("alarm-clock", 0.32)
  const done = motion.iconFinish("alarm-clock", 1)
  assert.equal(start.turn, 0)
  assert.ok(ringing.turn > 0 && Math.abs(ringing.x) > 0.2)
  assert.ok(Math.abs(done.turn - 2 * Math.PI) < 1e-9)
  assert.equal(done.alpha, 0)
  const tomato = motion.iconFinish("pomodoro", 0.35)
  assert.equal(tomato.turn, 0)
  assert.ok(tomato.y < -4 && tomato.scale > 1)
  assert.equal(motion.iconFinish("pomodoro", 1).alpha, 0)
})
