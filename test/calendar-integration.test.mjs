import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { mkdtempSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import test from "node:test"
import { fileURLToPath } from "node:url"
import { load } from "./load.mjs"

const Ics = load("IcsModel.js")
const Agenda = load("AgendaModel.js")
const calendar = (...fields) => ["BEGIN:VCALENDAR", "BEGIN:VEVENT", "UID:a", "SUMMARY:Test",
  ...fields, "END:VEVENT", "END:VCALENDAR", ""].join("\n")
const localLabel = time => {
  const d = new Date(time)
  return Agenda.isoDate(d) + " " + [d.getHours(), d.getMinutes()].map(n => String(n).padStart(2, "0")).join(":")
}
const labels = events => Array.from(events, e => e.date + " " + e.time)
const between = (s, from, to, localProbes) => Ics.parse(s, { from, to }, localProbes)

test("RDATE preserves its own time and zone", () => {
  const s = calendar("DTSTART:20261219T090000Z", "RDATE:20261220T170000Z",
    "RDATE;TZID=Asia/Kolkata:20261221T180000")
  assert.deepEqual(labels(between(s, "2026-12-18", "2026-12-23", "X-ISLAND-TZ2:Asia/Kolkata;+0530")), [
    "2026-12-19T09:00Z", "2026-12-20T17:00Z", "2026-12-21T12:30Z"
  ].map(localLabel))
})

test("daily selectors apply before count and weekly periods follow WKST", () => {
  const daily = calendar("DTSTART:20261219T090000Z", "RRULE:FREQ=DAILY;COUNT=3;BYDAY=SA,MO")
  assert.deepEqual(labels(between(daily, "2026-12-18", "2027-01-12")), [
    "2026-12-19T09:00Z", "2026-12-21T09:00Z", "2026-12-26T09:00Z"
  ].map(localLabel))
  const monthDay = calendar("DTSTART:20261130T090000Z", "RRULE:FREQ=DAILY;COUNT=2;BYMONTHDAY=-1")
  assert.deepEqual(labels(between(monthDay, "2026-11-28", "2027-01-12")), [
    "2026-11-30T09:00Z", "2026-12-31T09:00Z"
  ].map(localLabel))
  const weekly = calendar("DTSTART:20261220T090000Z", "RRULE:FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=SU,MO;WKST=SU")
  assert.deepEqual(labels(between(weekly, "2026-12-18", "2027-01-12")), [
    "2026-12-20T09:00Z", "2026-12-21T09:00Z", "2027-01-03T09:00Z", "2027-01-04T09:00Z"
  ].map(localLabel))
})

test("DST transitions use the exact offset; gaps and repeated times use the earlier offset", () => {
  const transitions = "X-ISLAND-TZ2:America/New_York;-05;2026-03-08,03,-04;2026-11-01,01,-05\n"
  for (const [wall, utc] of [
    ["20260308T090000", "2026-03-08T13:00Z"],
    ["20260308T023000", "2026-03-08T07:30Z"],
    ["20261101T013000", "2026-11-01T05:30Z"],
    ["20261101T090000", "2026-11-01T14:00Z"]
  ]) {
    const s = calendar("DTSTART;TZID=America/New_York:" + wall)
    assert.deepEqual(labels(between(s, "2026-01-01", "2026-12-31", transitions)), [localLabel(utc)])
  }
})

test("external reminder identity survives reordering, and the grid keeps repeat counts", () => {
  const input = "2026-12-19\t09:00\tStandup"
  const first = Agenda.parseExternal(input)
  const reordered = Agenda.parseExternal("2026-12-20\t09:00\tAnother\n" + input)
  const now = new Date(2026, 11, 19, 8, 50)
  const key = Agenda.dueReminders(first, now, 15)[0].key
  assert.equal(Agenda.dueReminders(reordered, now, 15)[0].key, key)
  const dots = Agenda.dotsForGrid(reordered.concat([{date: "2026-12-19", repeat: "weekly"}]), 2026, 11, 1)
  assert.equal(dots["2026-12-19"], 2)
  assert.equal(dots["2026-12-20"], 1)
  assert.equal(dots["2026-12-26"], 1)
  assert.equal(dots["2026-12-27"], undefined)
})

test("ICS helper emits transitions and rejects failed remote refresh without partial output", () => {
  const root = mkdtempSync(join(tmpdir(), "notch-ics-test-"))
  try {
    const file = join(root, "working.ics")
    writeFileSync(file, calendar("DTSTART;TZID=America/New_York:20260308T090000"))
    writeFileSync(join(root, "curl"), '#!/bin/bash\ncat >/dev/null\nexit 28\n', { mode: 0o700 })
    const helper = fileURLToPath(new URL("../scripts/ics-fetch.sh", import.meta.url))
    const env = { ...process.env, PATH: root + ":" + process.env.PATH, XDG_RUNTIME_DIR: root }
    const good = spawnSync("bash", [helper, file], { env, encoding: "utf8" })
    assert.equal(good.status, 0, good.stderr)
    assert.match(good.stdout, /^ISLAND-ICS-1\nX-ISLAND-TZ2:America\/New_York;/)
    assert.match(good.stdout, /\n\nBEGIN:VCALENDAR/)
    const opts = { from: "2026-03-07", to: "2026-03-10" }
    assert.deepEqual(labels(Ics.parseFetch(good.stdout, opts)), [localLabel("2026-03-08T13:00Z")])
    assert.equal(Ics.parseFetch("not a loader response", opts), null)
    const failed = spawnSync("bash", [helper, file, "https://example.invalid/private.ics"], { env, encoding: "utf8" })
    assert.equal(failed.status, 1)
    assert.equal(failed.stdout, "")
  } finally { rmSync(root, { recursive: true, force: true }) }
})

test("probe metadata is supplied separately from calendar properties", () => {
  const s = calendar("DTSTART;TZID=Asia/Kolkata:20261221T180000", "X-COLOR:green")
  const opts = { from: "2026-12-20", to: "2026-12-23" }
  const withProbe = Ics.parseFetch("ISLAND-ICS-1\nX-ISLAND-TZ2:Asia/Kolkata;+0530\n\n" + s, opts)
  const noProbe = Ics.parseFetch("ISLAND-ICS-1\n\n" + s, opts)
  assert.deepEqual(labels(withProbe), [localLabel("2026-12-21T12:30Z")])
  assert.deepEqual(labels(noProbe), [localLabel(new Date(2026, 11, 21, 18, 0))])
})

test("recurrence expansion shares a finite work budget", () => {
  const start = Ics.parseStamp("20261221T090000Z", {})
  const rule = Ics.parseRule("FREQ=DAILY;COUNT=2")
  const from = Date.UTC(2026, 11, 21)
  const to = Date.UTC(2026, 11, 25)
  const budget = { left: 4 }
  assert.equal(Ics.expandDates(start, rule, from, to, () => false, budget).length, 2)
  assert.equal(budget.left, 0)
  assert.equal(Ics.expandDates(start, rule, from, to, () => false, budget).length, 0)
  assert.ok(budget.left < 0)
})
