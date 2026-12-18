import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const settings = load("IslandSettings.js")
const id = "simayon.notch"
const json = value => JSON.parse(JSON.stringify(value))

test("layout applies related keys together without touching unrelated user data", () => {
  const raw = { id, cornerSize: "large", icsSources: "sample", futureSetting: true, focusMinutes: 17, cornerStyle: "dashboard" }
  const { entry, undo } = settings.applyLayout(raw, "corner", id)
  const corner = settings.normalize(entry)
  assert.equal(corner.cornerMode, true)
  assert.equal(corner.cornerDroplet, true)
  assert.equal(corner.floating, true)
  assert.equal(corner.statusStrip, true)
  assert.equal(corner.cornerStyle, "rings")
  assert.equal(corner.cornerSize, "large")
  assert.equal(entry.futureSetting, true)
  assert.equal(entry.icsSources, "sample")
  assert.equal(entry.focusMinutes, 17)
  assert.deepEqual(json(settings.undoLayout({ ...entry, focusMinutes: 19 }, undo, id)), { ...raw, focusMinutes: 19 })
})

test("fresh and upgraded entries can switch back to Clock Notch", () => {
  assert.equal(settings.applyLayout({ id }, "invalid", id), null)
  const corner = settings.applyLayout({ id }, "corner", id).entry
  const clock = settings.normalize(settings.applyLayout(corner, "clock", id).entry)
  assert.equal(clock.clock, true)
  assert.equal(clock.anchor, "clock")
  assert.equal(clock.cornerMode, false)
  assert.equal(clock.floating, false)
  assert.equal(clock.statusStrip, false)
  assert.equal(clock.cornerStyle, "rings")
})

test("monitor pin survives unlink/reconnect and falls back deterministically", () => {
  assert.deepEqual(json(settings.monitorTargets(["eDP-2", "HDMI-A-1"], "eDP-2")), ["eDP-2"])
  assert.deepEqual(json(settings.monitorTargets(["eDP-2", "DP-2"], "HDMI-A-1")), ["DP-2"])
  assert.deepEqual(json(settings.monitorTargets(["eDP-2", "HDMI-A-1", "DP-2"], "HDMI-A-1")), ["HDMI-A-1"])
  assert.deepEqual(json(settings.monitorTargets([], "HDMI-A-1")), [])
  assert.deepEqual(json(settings.monitorTargets(["eDP-2", "HDMI-A-1"], "*")), ["HDMI-A-1", "eDP-2"])
  assert.equal(settings.normalize({}).monitor, "*")
})
