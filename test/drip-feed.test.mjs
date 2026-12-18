import test from "node:test"
import assert from "node:assert/strict"
import { load } from "./load.mjs"

const motion = load("FocusMotion.js")

test("each deposit follows attachment, accelerating fall and impact", () => {
  const at = (t) => motion.feedAt(10000, t, 33)
  assert.equal(at(1240).live, false)
  assert.equal(at(1420).attached, true)
  assert.equal(at(1560).airborne, true)
  assert.ok(at(1640).fall > at(1560).fall)
  assert.equal(at(1700).fill, 0)
  assert.ok(at(1810).impactAge >= 0)
  assert.ok(at(1810).fill > 0 && at(1810).fill < 0.2)
  assert.equal(at(2290).fill, 0.2)
  assert.equal(at(2290).live, false)
  assert.equal(at(10000).fill, 1)
})

test("ripples start at impact, decay, and never run between drops", () => {
  assert.equal(motion.rippleAt(0, -1, 1), 0)
  assert.ok(Math.abs(motion.rippleAt(0, 0, 1)) > Math.abs(motion.rippleAt(0, 120, 1)))
  assert.equal(motion.rippleAt(0, 450, 1), 0)
  assert.equal(motion.feedAt(300000, 1000, 33).live, false)
})

test("the completion splash spreads from contact and then settles", () => {
  assert.equal(motion.splashAt(0).spread, 1)
  assert.equal(motion.splashAt(0).beadAlpha, 0)
  assert.ok(motion.splashAt(0.11).spread > 2)
  assert.ok(motion.splashAt(0.12).beadLift > 0)
  assert.ok(motion.splashAt(0.4).spread - 1 < 1e-8)
  assert.equal(motion.splashAt(0.4).beadAlpha, 0)
})
