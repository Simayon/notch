import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const policy = load("CuePolicy.js")
const offer = (state, reason, now, options = {}) => policy.offer(state, {
  kind: policy.kindForReason(reason, options.payload), reason, channel: "peek", duration: 500, ...options
}, now)

test("held OSD persists with its own payload until replaced or closed", () => {
  const media = load("IslandModel.js")
  const payload = media.osdState(JSON.stringify({ value: 40, duration: 0 }))
  assert.equal(payload.duration, 0)
  assert.equal(media.osdState('{"duration":"0"}').duration, 0)
  assert.equal(media.osdState("{}").duration, 1200)
  const shown = offer(policy.empty(), "osd", 100, { duration: payload.duration, payload }).state
  assert.equal(shown.active.until, Infinity)
  assert.equal(shown.active.payload.progress, 0.4)
  assert.equal(policy.expire(shown, 60_000, false), shown)
  const refreshed = offer(shown, "osd", 60_001, { duration: 0, payload: { progress: 0.6 } })
  assert.equal(refreshed.result, "refreshed")
  assert.equal(refreshed.state.active.channel, "peek")
  assert.equal(refreshed.state.active.payload.progress, 0.6)
  assert.equal(policy.clear(refreshed.state).active, null)
})

test("a hovered notification extends the active cue's deadline without reoffering it", () => {
  const first = offer(policy.empty(), "notification", 100, { id: "note:1" }).state
  assert.equal(policy.expire(first, 599, true), first)
  const held = policy.expire(first, 600, true)
  assert.equal(first.active.until, 600)
  assert.equal(held.active.id, "note:1")
  assert.equal(held.active.until, 1_100)
  assert.equal(policy.expire(held, 1_100, false).active, null)
  assert.equal(offer(held, "batteryCritical", 700, { id: "critical:1" }).result, "accepted")
  assert.equal(policy.expire(held, 1_100, true).active.until, 1_600)
})

test("center cue replacement discards old payload and quiet mode does not replay consumed IDs", () => {
  const focus = offer(policy.empty(), "focusComplete", 10, {
    channel: "center", id: "focus:1", payload: { style: "pomodoro" }
  }).state
  assert.equal(focus.active.payload.style, "pomodoro")
  const download = offer(focus, "downloadComplete", 20, { channel: "center", id: "download:1" }).state
  assert.equal(download.active.payload, null)
  assert.equal(download.active.kind, "downloadComplete")
  const quiet = offer(download, "usbAdded", 25, { channel: "center", id: "usb:1", quiet: true })
  assert.equal(quiet.result, "quiet")
  const critical = offer(quiet.state, "batteryCritical", 30, { id: "battery:1", quiet: true }).state
  assert.equal(critical.active.channel, "peek")
  const ended = policy.expire(critical, 530, false)
  assert.equal(ended.active, null)
  assert.equal(offer(ended, "focusComplete", 531, { id: "focus:1" }).result, "duplicate")
  assert.equal(offer(ended, "usbAdded", 532, { id: "usb:1" }).result, "duplicate")
})

test("USB add/remove updates capacity with the latest cue and never leaks old data", () => {
  const added = offer(policy.empty(), "usbAdded", 10, {
    channel: "center", payload: { capacity: "64 GB" }
  }).state
  const removed = offer(added, "usbRemoved", 20, { channel: "center" }).state
  assert.equal(removed.active.reason, "usbRemoved")
  assert.equal(removed.active.payload, null)
  assert.equal(policy.expire(removed, 520, false).active, null)
})

test("notification expiry advances once; a preemption distinguishes ordinary peeks from no replay", () => {
  const notification = offer(policy.empty(), "notification", 0).state.active
  const held = { ...notification, until: 700 }
  const track = offer(policy.empty(), "track", 0).state.active
  const danger = offer(policy.empty(), "batteryCritical", 0).state.active
  const focus = offer(policy.empty(), "focusComplete", 0, { channel: "center" }).state.active
  assert.equal(policy.notificationTransition(notification, null, false), "advance")
  assert.equal(policy.notificationTransition(notification, held, false), "keep")
  assert.equal(policy.notificationTransition(notification, track, false), "return")
  assert.equal(policy.notificationTransition(notification, danger, false), "consume")
  assert.equal(policy.notificationTransition(notification, focus, false), "consume")
  assert.equal(policy.notificationTransition(focus, null, false), "consume")
  assert.equal(policy.notificationTransition(notification, null, true), "consume")
})

test("battery center cue consumes a pending notification advance without replay", () => {
  const past = offer(policy.empty(), "notification", 0).state.active
  assert.equal(policy.notificationTransition(past, null, false), "advance")
  const battery = offer(policy.empty(), "batteryLow", 510, { channel: "center" }).state
  assert.equal(policy.notificationTransition(null, battery.active, false), "consume")
  assert.equal(offer(battery, "notification", 750).result, "suppressed")
  const ended = policy.expire(battery, 1010, false)
  assert.equal(policy.notificationTransition(battery.active, ended.active, false), "consume")
  assert.equal(offer(ended, "notification", 1011).result, "accepted")
})

test("OSD accepts objects only and caps finite timeout values", () => {
  const model = load("IslandModel.js")
  for (const value of [null, false, 42, [], "message"]) {
    assert.equal(model.osdState(JSON.stringify(value)), null)
  }
  assert.equal(model.osdState('{"duration":30001}').duration, 30000)
  assert.equal(model.osdState('{"duration":-1}').duration, 1200)
  assert.equal(model.osdState('{"duration":0}').duration, 0)
})

test("quiet mode admits direct volume and brightness feedback, not passive or unrelated OSDs", () => {
  const model = load("IslandModel.js")
  for (const icon of ["brightness", "volume-high", "volume-muted"]) {
    const payload = model.osdState(JSON.stringify({icon, value: 40}))
    assert.equal(payload.levelControl, true)
    assert.equal(offer(policy.empty(), "osd", 100, {quiet:true, payload}).result, "quiet")
    const direct = offer(policy.empty(), "osd", 100, {quiet:true, payload:{...payload,directControl:true}})
    assert.equal(direct.result, "accepted")
    assert.equal(direct.state.active.reason, "osd")
    assert.equal(direct.state.active.kind, "osdControl")
    assert.equal(policy.allowedWhileQuiet(direct.state.active.kind), true)
    assert.equal(offer(direct.state, "batteryCritical", 110, {quiet:true}).result, "accepted")
  }
  assert.equal(model.osdState('{"icon":"brightness","message":"hello"}').levelControl,false)
  assert.equal(model.osdState('{"icon":"keyboard","value":40}').levelControl,false)
})
