import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const { capsWanted, speedWanted } = load("StatusPolling.js")

test("speed samples are needed only for a shown, configured, connected consumer", () => {
  const both = ["speed", "caps"]
  assert.equal(speedWanted(true, both, "off", true, "wlan0"), false)
  assert.equal(speedWanted(false, both, "always", true, "wlan0"), false)
  assert.equal(speedWanted(true, ["caps"], "always", true, "wlan0"), false)
  assert.equal(speedWanted(true, both, "always", true, ""), false)
  assert.equal(speedWanted(true, both, "always", false, "wlan0"), true)
  assert.equal(speedWanted(true, both, "transfer", false, "wlan0"), true)
  assert.equal(speedWanted(true, both, "hover", false, "wlan0"), false)
  assert.equal(speedWanted(true, both, "hover", true, "wlan0"), true)
})

test("Caps samples require a visible strip and a Caps slot", () => {
  assert.equal(capsWanted(false, ["caps"]), false)
  assert.equal(capsWanted(true, ["speed"]), false)
  assert.equal(capsWanted(true, ["caps"]), true)
})
