import test from "node:test"
import assert from "node:assert/strict"
import { load, readJson } from "./load.mjs"

const settings = load("IslandSettings.js")
const manifest = readJson("manifest.json")

test("focus finish style defaults and manifest schema stay in sync", () => {
  const spec = settings.spec("focusFinish")
  assert.deepEqual(Array.from(spec.options), ["splash", "bubble-pop"])
  assert.equal(spec.def, "splash")
  assert.equal(settings.normalize({}).focusFinish, "splash")
  assert.equal(settings.normalize({focusFinish: "unknown"}).focusFinish, "splash")

  const defaults = manifest.barWidget.defaults
  const schema = manifest.barWidget.schema.find(item => item.key === "focusFinish")
  assert.equal(defaults.focusFinish, "splash")
  assert.deepEqual(schema.options, ["splash", "bubble-pop"])
  assert.equal(schema.defaultValue, "splash")
})

test("glance and media settings defaults and options stay in sync", () => {
  for (const [key, options, defaultValue] of [
    ["defaultGlance", ["auto", "unread", "now-playing", "focus-timer"], "auto"],
    ["mediaPreset", ["sleeve", "compact"], "sleeve"],
  ]) {
    const spec = settings.spec(key)
    const schema = manifest.barWidget.schema.find(item => item.key === key)
    assert.deepEqual(Array.from(spec.options), options)
    assert.equal(spec.def, defaultValue)
    assert.equal(settings.normalize({})[key], defaultValue)
    assert.equal(settings.normalize({[key]: "unknown"})[key], defaultValue)
    assert.equal(manifest.barWidget.defaults[key], defaultValue)
    assert.deepEqual(schema.options, options)
    assert.equal(schema.defaultValue, defaultValue)
  }
})
