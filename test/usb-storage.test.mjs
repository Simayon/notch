import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const model = load("UsbStorageModel.js")
const snapshot = (...devices) => model.drives(JSON.stringify({ blockdevices: devices }))
const disk = { kname: "sdb", type: "disk", tran: "usb" }
const part = { kname: "sdb1", type: "part", tran: "usb" }
const nvme = { kname: "nvme0n1", type: "disk", tran: "nvme" }

test("USB cue follows only whole USB drives and ignores initial inventory", () => {
  const empty = snapshot(nvme)
  const plugged = snapshot(nvme, disk, part)
  assert.deepEqual(Array.from(plugged), ["sdb"])
  assert.equal(model.transition(null, plugged), "")
  assert.equal(model.transition(empty, plugged), "usbAdded")
  assert.equal(model.transition(plugged, snapshot(disk, nvme)), "")
  assert.equal(model.transition(plugged, empty), "usbRemoved")
  assert.equal(model.transition(plugged, model.drives("failed")), "")
})

test("USB cues stay quiet and yield to important alerts, but reflect a quick unplug", () => {
  const policy = load("CuePolicy.js")
  const offer = (active, kind, now, quiet = false) => policy.offer(active, { kind, quiet, duration: 850 }, now)
  const plugged = offer(policy.empty(), "usbAdded", 0)
  assert.equal(offer(plugged.state, "usbRemoved", 10).state.active.kind, "usbRemoved")
  assert.equal(offer(policy.empty(), "usbAdded", 0, true).result, "quiet")
  const critical = offer(plugged.state, "batteryCritical", 20)
  assert.equal(critical.state.active.kind, "batteryCritical")
  assert.equal(offer(critical.state, "usbRemoved", 30).result, "suppressed")
})
