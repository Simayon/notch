import assert from "node:assert/strict"
import test from "node:test"
import { load } from "./load.mjs"

const world = load("IslandModel.js")
test("world clock carries the offset and local minute for the native daylight strip", () => {
  const zones = { "Asia/Kolkata": { abbr: "IST", offset: 330 }, "Europe/London": { abbr: "GMT", offset: 0 } }
  const now = Date.UTC(2026, 11, 21, 10, 0)
  const kolkata = world.worldRow({ name: "Kolkata", zone: "Asia/Kolkata" }, zones, now, true)
  assert.equal(kolkata.minuteOfDay, 930)
  assert.equal(kolkata.offsetMinutes, 330)
  assert.equal(kolkata.time, "15:30")
  const shift = world.worldScrubMinutes(kolkata.minuteOfDay, 1)
  assert.equal(shift, 509)
  assert.equal(world.worldRow({name: "London", zone: "Europe/London"}, zones, now + shift * 60000, true).time, "18:29")
  assert.equal(world.worldScrubMinutes(930, -1), -930)
  assert.equal(world.worldScrubMinutes(930, NaN), 0)
})

const cities = load("IslandCities.js")
test("world city picker uses the stock catalog, hides tracked zones and has an offline fallback", () => {
  const stock = [
    ["London", "Europe/London"],
    ["Tokyo", "Asia/Tokyo"],
    ["Los Angeles", "America/Los_Angeles"],
    ["Other LA", "America/Los_Angeles"]
  ]
  assert.deepEqual(Array.from(cities.worldMatches(stock, [{ zone: "Asia/Tokyo" }], "tokyo")), [])
  assert.deepEqual(Array.from(cities.worldMatches(stock, [], "LOS ANGELES")), [stock[2]])
  assert.equal(cities.worldMatches([], [], "Kolkata")[0][1], "Asia/Kolkata")
})

test("scrubbing over a daylight-saving jump uses the correct clock and abbreviation", () => {
  const time = load("IslandModel.js")
  const before = Date.UTC(2026, 2, 8, 6, 59)
  const after = Date.UTC(2026, 2, 8, 7, 30)
  const probe = time.parseZoneProbe([
    "America/New_York|EST|-0500",
    "America/New_York  Sun Mar  8 06:59:59 2026 UT = Sun Mar  8 01:59:59 2026 EST isdst=0 gmtoff=-18000",
    "America/New_York  Sun Mar  8 07:00:00 2026 UT = Sun Mar  8 03:00:00 2026 EDT isdst=1 gmtoff=-14400"
  ].join("\n"))
  const city = { name: "New York", zone: "America/New_York" }
  assert.equal(time.worldRow(city, probe, before, true).time, "01:59")
  const preview = time.worldRow(city, probe, after, true)
  assert.equal(preview.time, "03:30")
  assert.equal(preview.abbr, "EDT")
})

test("cities sharing a time zone retain separate rows and known locations", () => {
  const cities = load("IslandCities.js")
  const zone = "Asia/Kolkata"
  const pair = [{name: "Delhi", zone}, {name: "Kolkata", zone}]
  const catalog = [["Delhi", zone, 28.65, 77.23]]
  assert.equal(cities.matchingCity(pair, "Kolkata", zone), 1)
  assert.equal(cities.catalogPlace(catalog, "Kolkata", zone), null)
  assert.equal(cities.catalogPlace(catalog, "Delhi", zone)[2], 28.65)
})
