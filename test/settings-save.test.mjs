import { strict as assert } from "node:assert"
import { readFileSync } from "node:fs"
import test from "node:test"
import vm from "node:vm"
import { load } from "./load.mjs"

const service = readFileSync(new URL("../Service.qml", import.meta.url), "utf8")
const methods = service.slice(service.indexOf("  function saveSetting("), service.indexOf("  property var layoutUndo"))
  + service.slice(service.indexOf("  function writeEntry("), service.indexOf("  // Serialize host commands"))

function fixture({ persist = true, save = true } = {}) {
  const c = vm.createContext({
    caps: { persist },
    console: { warn() {} },
    privateKeys: ["icsSources"],
    privateBlocked: false,
    settingsWriteFailed: false,
    settings: { id: "simayon.notch", language: "es" },
    IslandSettings: load("IslandSettings.js"),
    pluginId: "simayon.notch",
    shell: { updateEntryInline() {
      if (save === "throw") throw Error("test refusal")
      return save
    } },
    runThen(command, finish) {
      c.command = Array.from(command)
      c.finish = finish
      return true
    }
  })
  c.root = c
  vm.runInContext(methods, c)
  return c
}

test("an inline settings refusal or exception never publishes the unsaved value", () => {
  for (const save of [false, "throw"]) {
    const c = fixture({ save })
    assert.equal(c.saveSetting("language", "es"), true)
    assert.equal(c.settingsWriteFailed, false)
    assert.equal(c.saveSetting("language", "pt"), false)
    assert.equal(c.settings.language, "es")
    assert.equal(c.settingsWriteFailed, true)
  }
  const c = fixture()
  assert.equal(c.saveSetting("language", "pt"), true)
  assert.equal(c.settings.language, "pt")
  assert.equal(c.settingsWriteFailed, false)
})

test("legacy settings wait for command success and retain concurrent changes", () => {
  const c = fixture({ persist: false })
  assert.equal(c.saveSetting("language", "pt"), true)
  assert.deepEqual(c.command, ["omarchy", "bar", "set", "simayon.notch", "language", '"pt"', "--json"])
  assert.equal(c.settings.language, "es")
  c.finish(false)
  assert.equal(c.settings.language, "es")
  assert.equal(c.settingsWriteFailed, true)

  c.saveSetting("language", "pt")
  c.settings = { ...c.settings, openWidth: 700 }
  c.finish(true)
  assert.equal(c.settings.language, "pt")
  assert.equal(c.settings.openWidth, 700)
  assert.equal(c.settingsWriteFailed, false)
})

test("private settings are never passed to the legacy subprocess", () => {
  const c = fixture({ persist: false })
  assert.equal(c.saveSetting("icsSources", "https://calendar.example/private.ics"), false)
  assert.equal(c.privateBlocked, true)
  assert.equal(c.command, undefined)
  assert.equal(c.settings.icsSources, undefined)
})

test("each ordinary setting updates the normalized config immediately and preserves unrelated preferences", () => {
  const c = fixture()
  const { SCHEMA, normalize, isDefault } = c.IslandSettings
  for (const s of SCHEMA) {
    // These settings use the separate service handoff, covered by takeover tests.
    if (s.key === "notifications" || s.key === "osd") continue
    const choices = {
      bool: [true, false],
      enum: s.options,
      int: [s.min, s.max, s.def],
      string: ["test-value", s.def],
      tristate: [true, false, null],
      weekday: [1, 6, 7, null],
      cities: [[{ name: "Test City", zone: "Asia/Kolkata" }], []]
    }[s.type]
    for (const value of choices) {
      c.settings = { id: "simayon.notch", preserved: "unrelated" }
      assert.equal(c.saveSetting(s.key, value), true, s.key)
      assert.deepEqual(JSON.parse(JSON.stringify(normalize(c.settings)[s.key])), value, s.key)
      assert.equal(Object.hasOwn(c.settings, s.key), !isDefault(s.key, value), s.key)
      assert.equal(c.settings.preserved, "unrelated", s.key)
    }
  }
})
