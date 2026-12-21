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
