import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

test("world clock throttles timezone probes using epoch milliseconds", () => {
  const m = load("IslandModel.js")
  const start = Date.UTC(2026, 11, 19, 7)
  assert.equal(m.zoneProbeDue("Asia/Kolkata", "", start, 0), true)
  assert.equal(m.zoneProbeDue("Asia/Kolkata", "Asia/Kolkata", start + 1000, start), false)
  assert.equal(m.zoneProbeDue("Asia/Kolkata", "Asia/Kolkata", start + 1_800_000, start), true)
  assert.equal(m.zoneProbeDue("Asia/Kolkata", "Asia/Kolkata", start - 5000, start), true)
  assert.equal(m.zoneProbeDue("Pacific/Tahiti", "Asia/Kolkata", start + 50, start), true)
})

test("reminders wake for the next time, dedupe inside a window, and roll over locally", () => {
  const m = load("AgendaModel.js")
  const events = m.cleanAll([
    {id:"a",date:"2026-12-19",time:"12:00",title:"Early",remind:10},
    {id:"b",date:"2026-12-19",time:"12:20",title:"Later",remind:5},
    {id:"c",date:"2026-12-19",time:"",title:"All day"}
  ])
  const at = (h, min) => new Date(2026, 11, 19, h, min)
  const next = m.reminderDeadline(events, at(11,40), 0, {})
  assert.equal(next, at(11,50).getTime())
  const lastCheck = at(11,40)
  assert.equal(m.reminderNeedsRefresh(at(11,42), next, lastCheck.getTime(), lastCheck.getTimezoneOffset()), false)
  assert.equal(m.reminderNeedsRefresh(at(11,58), next, lastCheck.getTime(), lastCheck.getTimezoneOffset()), true)
  assert.equal(m.reminderNeedsRefresh(at(11,35), next, lastCheck.getTime(), lastCheck.getTimezoneOffset()), true)
  assert.equal(m.reminderNeedsRefresh(at(11,42), next, lastCheck.getTime(), lastCheck.getTimezoneOffset() + 60), true)
  const due = m.dueReminders(events, at(11,58), 0)
  assert.equal(due.length, 1)
  const fired = {[due[0].key]:true}
  assert.equal(m.reminderDeadline(events, at(11,58), 0, fired), at(12,15).getTime())
  assert.equal(m.reminderDeadline(events, at(13,0), 0, fired), new Date(2026, 11, 20).getTime())
})
