import { strict as assert } from "node:assert"
import { readFileSync } from "node:fs"
import test from "node:test"
import vm from "node:vm"
import { load } from "./load.mjs"

// Exercise the Service's actual handoff methods. The QML Process, settle
// timer, and shell entry writer are replaced so tests never touch the desktop.
const source = readFileSync(new URL("../Service.qml", import.meta.url), "utf8")
const methods = source.slice(source.indexOf("  function commandFinished("), source.indexOf("  function placeByClock("))
  + source.slice(source.indexOf("  function writeMarker("), source.indexOf("  // Disabling or removing the island"))

function service({ notifications = "off", osd = false, persist = true, save = true } = {}) {
  const s = vm.createContext({
    commandRunner: { running: false },
    settle: { running: false, fn: null },
    _afterCommand: null,
    _probeTries: 0,
    notifyFailed: false,
    takeoverError: "",
    stock: { notifications: notifications !== "island", osd: !osd },
    settings: { notifications, osd },
    caps: { persist },
    agendaDir: "/unused",
    pluginId: "simayon.notch",
    IslandSettings: load("IslandSettings.js"),
    console: { warn() {} },
    settleThen(fn) { s.settle.fn = fn; s.settle.running = true },
    writeEntry(entry) { s.settings = entry; return save }
  })
  // QML unqualified methods/properties refer to their containing object.
  s.root = s
  Object.defineProperties(s, {
    cfg: { get: () => s.IslandSettings.normalize(s.settings) },
    notificationsLive: { get: () => s.cfg.notifications === "island" && !s.stock.notifications && !s.notifyFailed },
    osdEnabled: { get: () => s.cfg.osd }
  })
  vm.runInContext(methods, s)
  function settle() {
    assert.equal(s.settle.running, true)
    const finish = s.settle.fn
    s.settle.running = false
    s.settle.fn = null
    finish()
  }
  function command(parts, { ok = true, applies = ok } = {}) {
    assert.equal(s.commandRunner.running, true)
    const command = Array.from(s.commandRunner.command)
    assert.deepEqual(command.slice(0, 3), ["timeout", "--kill-after=2s", "10s"])
    assert.deepEqual(command.slice(3, 3 + parts.length), parts)
    if (applies && command[4] === "plugin") {
      s.stock[command[6].replace("omarchy.", "")] = command[5] === "enable"
    }
    s.commandRunner.running = false
    s.commandFinished(ok)
    settle()
  }
  return { s, command, settle }
}

const marker = ["sh", "-c"]
const clear = ["rm", "-f", "/unused/notifications.takeover"]
const disable = (key) => ["omarchy", "plugin", "disable", "omarchy." + key]
const enable = (key) => ["omarchy", "plugin", "enable", "omarchy." + key]

test("successful takeover and handback keep one notification owner and serialize writes", () => {
  const { s, command, settle } = service()
  assert.equal(s.setNotifications("island"), true)
  assert.equal(s.setOsd(true), false)
  command(marker)
  assert.equal(s.cfg.notifications, "off")
  command(disable("notifications"))
  assert.equal(s.notificationsLive, true)
  assert.equal(s.setOsd(true), false)
  settle()

  assert.equal(s.setNotifications("off"), true)
  assert.equal(s.notificationsLive, false)
  assert.equal(s.stock.notifications, false)
  settle()
  command(enable("notifications"))
  assert.equal(s.stock.notifications, true)
  command(clear)
})

test("failed notification disable does not activate Notch and restores partly stopped stock", () => {
  const { s, command } = service()
  s.setNotifications("island")
  command(marker)
  command(disable("notifications"), { ok: false, applies: true })
  assert.equal(s.cfg.notifications, "off")
  assert.equal(s.takeoverError, "notifications")
  command(enable("notifications"), { ok: false })
  command(enable("notifications"))
  command(clear)
  assert.equal(s.stock.notifications, true)
})

test("a rejected OSD settings write restores stock and reverts the tentative setting", () => {
  const { s, command, settle } = service({ save: false })
  s.setOsd(true)
  command(disable("osd"))
  assert.equal(s.osdEnabled, false)
  settle()
  command(enable("osd"))
  assert.equal(s.stock.osd, true)
  assert.equal(s.takeoverError, "osd")
})

test("legacy setting command failure restores stock OSD without claiming ownership", () => {
  const { s, command } = service({ persist: false })
  s.setOsd(true)
  command(disable("osd"))
  command(["omarchy", "bar", "set", "simayon.notch", "osd", "true", "--json"], { ok: false })
  command(enable("osd"))
  assert.equal(s.osdEnabled, false)
  assert.equal(s.stock.osd, true)
})

test("marker failure stops takeover before disabling stock notifications", () => {
  const { s, command } = service()
  s.setNotifications("island")
  command(marker, { ok: false })
  assert.equal(s.commandRunner.running, false)
  assert.equal(s.cfg.notifications, "off")
  assert.equal(s.stock.notifications, true)
  assert.equal(s.takeoverError, "notifications")
})

test("failed restore keeps the recovery marker and caps retries", () => {
  const { s, command } = service()
  s.setNotifications("island")
  command(marker)
  command(disable("notifications"), { ok: false, applies: true })
  command(enable("notifications"), { ok: false })
  command(enable("notifications"), { ok: false })
  assert.equal(s.commandRunner.running, false)
  assert.equal(s.takeoverError, "notifications")
})

test("notification probe recovery restores stock even when the off preference cannot save", () => {
  const { s, command, settle } = service({ notifications: "island", save: false })
  s.notifyFailed = true
  s.setNotifications("off")
  settle()
  command(enable("notifications"))
  command(clear)
  assert.equal(s.stock.notifications, true)
  assert.equal(s.notificationsLive, false)
})
