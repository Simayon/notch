import test from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const service = readFileSync(new URL("../Service.qml", import.meta.url), "utf8")
const warnings = service.match(/  function checkBatteryWarnings\(\) \{[\s\S]*?\n  \}/)[0]
const powerChange = service.match(/  onChargingChanged: (\{[\s\S]*?\n  \})/)[1]

test("docked corner nudges once at low and peeks once at critical per discharge", () => {
  const events = []
  const state = vm.createContext({
    _batteryReady: false, hasBattery: true, charging: false, batteryLevel: 20,
    _lowWarned: false, _criticalWarned: false, _batteryCycle: 0,
    criticalBatteryPercent: 15, batteryNote: "", centerCueKind: "", cfg: { floating: false, cornerMode: true, statusStrip: true, cornerDroplet: true },
    showCenterCue: (...cue) => events.push(cue), peek: (...cue) => events.push(cue),
    dismissCue: () => events.push(["dismiss"])
  })
  vm.runInContext(warnings + "\nfunction powerChange() " + powerChange, state)
  state.checkBatteryWarnings()
  assert.deepEqual(events, [])
  state._batteryReady = true
  state.checkBatteryWarnings()
  state.checkBatteryWarnings()
  assert.deepEqual(events, [["batteryLow", 1000]])
  state.batteryLevel = 15
  state.checkBatteryWarnings()
  state.checkBatteryWarnings()
  assert.deepEqual(events.at(-1), ["batteryCritical", 1350, "battery:0"])
  state.centerCueKind = "batteryCritical"
  state.charging = true
  state.powerChange()
  state.checkBatteryWarnings()
  assert.deepEqual(events.slice(2), [["dismiss"]])
  state.charging = false
  state.centerCueKind = ""
  state.batteryLevel = 65
  state.powerChange()
  assert.equal(events.length, 3)
  state.batteryLevel = 14
  state.checkBatteryWarnings()
  assert.deepEqual(events.at(-1), ["batteryCritical", 1350, "battery:1"])
})
