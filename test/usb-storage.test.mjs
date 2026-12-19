import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const model = load("UsbStorageModel.js")
const snapshot = (...devices) => model.drives(JSON.stringify({ blockdevices: devices }))
const disk = { kname: "sdb", type: "disk", tran: "usb", size: 32017047552 }
const part = { kname: "sdb1", type: "part", tran: "usb" }
const nvme = { kname: "nvme0n1", type: "disk", tran: "nvme" }

test("USB cue follows only whole USB drives and ignores initial inventory", () => {
  const empty = snapshot(nvme)
  const plugged = snapshot(nvme, disk, part)
  assert.deepEqual(Array.from(plugged, drive => drive.name), ["sdb"])
  assert.equal(model.transition(null, plugged), null)
  assert.equal(model.capacity(model.transition(empty, plugged).bytes), "32 GB")
  assert.equal(model.capacity(1500000000000), "1.5 TB")
  assert.equal(model.capacity(0), "")
  assert.equal(model.capacity(-1), "")
  assert.equal(model.transition(empty, plugged).kind, "usbAdded")
  assert.equal(model.transition(plugged, snapshot(disk, nvme)), null)
  assert.equal(model.transition(plugged, empty).kind, "usbRemoved")
  assert.equal(model.transition(plugged, model.drives("failed")), null)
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

test("USB input metadata separates mice and keyboards and collapses duplicate interfaces", () => {
  const record = (port, iface, event, role, bus = "usb") =>
    "P: /devices/pci0000:00/0000:00:14.0/usb1/1-" + port + "/1-" + port + ":1." + iface + "/input/input" + event + "/event" + event
      + "\nN: input/event" + event + "\nE: ID_BUS=" + bus + "\nE: ID_INPUT_" + role + "=1\n"
  const mouse = record(4, 0, 12, "MOUSE")
  const extraMouseNode = record(4, 1, 13, "MOUSE")
  const keyboard = record(5, 0, 14, "KEYBOARD")
  const builtIn = record(6, 0, 15, "KEYBOARD", "i8042")
  const pointer = model.inputs([mouse, extraMouseNode, builtIn].join("\n"))
  const both = model.inputs([mouse, keyboard, builtIn].join("\n"))
  assert.equal(pointer.length, 1)
  assert.equal(both.length, 2)
  assert.equal(model.inputTransition(null, both), "")
  assert.equal(model.inputTransition([], pointer), "mouseAdded")
  assert.equal(model.inputTransition(pointer, both), "keyboardAdded")
  assert.equal(model.inputTransition(both, pointer), "keyboardRemoved")
  assert.equal(model.inputTransition(pointer, []), "mouseRemoved")
})
