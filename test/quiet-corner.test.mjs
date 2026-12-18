import assert from "node:assert/strict"
import test from "node:test"
import { load, readJson } from "./load.mjs"

test("critical battery setting defaults to 15% and cannot exceed quiet warning", () => {
  const settings = load("IslandSettings.js")
  const key = "criticalBatteryPercent"
  assert.equal(settings.normalize({})[key], 15)
  assert.equal(settings.normalize({ [key]: 18 })[key], 18)
  assert.equal(settings.normalize({ [key]: 35 })[key], 20)
  assert.equal(settings.normalize({ [key]: 1 })[key], 5)
  const spec = settings.toManifestSchema().schema.find(s => s.key === key)
  const manifest = readJson("manifest.json").barWidget
  assert.equal(manifest.defaults[key], spec.defaultValue)
  const item = manifest.schema.find(s => s.key === key)
  for (const k of ["min", "max", "step", "type", "defaultValue"]) assert.equal(item[k], spec[k])
})

test("critical battery preempts a download and neither bypasses quiet mode incorrectly", () => {
  const policy = load("CuePolicy.js")
  const cue = (kind, id, quiet = false) => ({ kind, id, quiet, duration: 1000 })
  const download = policy.offer(policy.empty(), cue("downloadComplete", "d1"), 10)
  assert.equal(download.result, "accepted")
  const critical = policy.offer(download.state, cue("batteryCritical", "b1", true), 20)
  assert.equal(critical.state.active.kind, "batteryCritical")
  assert.equal(policy.offer(policy.clear(critical.state), cue("downloadComplete", "d1"), 30).result, "duplicate")
  assert.equal(policy.offer(policy.empty(), cue("batteryLow", "", true), 10).result, "quiet")
})
