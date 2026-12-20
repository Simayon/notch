import assert from "node:assert/strict"
import test from "node:test"
import { readFileSync } from "node:fs"
import { load, plain } from "./load.mjs"

const settings = load("IslandSettings.js")
const model = load("IslandModel.js")
const t = key => model.t("en", key)

function describe(key, page) {
  if (key === "@layoutSetup") return [t("grp_layout"), t("layout_clock"), t("layout_corner")].join(" ")
  if (key === "@monitorSetup") return "monitor display screen"
  const spec = settings.spec(key)
  return [t("set_" + key), t("hint_" + key), t("sec_" + page), ...(spec.options || []).map(o => t("opt_" + o))].join(" ")
}

test("settings open on layout and retain every settings control", () => {
  assert.equal(settings.DEFAULT_SECTION, "look")
  assert.equal(new Set(settings.SECTIONS).size, settings.SECTIONS.length)
  const keys = new Set(settings.SECTIONS.flatMap(section => settings.GROUPS[section].flatMap(g => Array.from(g.keys))))
  for (const { key } of settings.SCHEMA) assert.ok(keys.has(key === "monitor" ? "@monitorSetup" : key), key)
  assert.ok(settings.GROUPS.corner[0].keys.includes("@cornerEntry"))
})

test("search includes choice labels and setup actions, without duplicate controls", () => {
  const result = plain(settings.searchGroups(" lyrics on top ", describe))
  assert.deepEqual(result, [{ section: "corner", keys: ["cornerLyrics"] }])
  const music = plain(settings.searchGroups("lyrics", describe)).flatMap(g => g.keys)
  assert.equal(music.filter(key => key === "cornerLyrics").length, 1)
  assert.ok(music.includes("lyricsPeek"))
  assert.ok(plain(settings.searchGroups("display", describe)).flatMap(g => g.keys).includes("@monitorSetup"))
  assert.ok(plain(settings.searchGroups("clock notch", describe)).flatMap(g => g.keys).includes("@layoutSetup"))
  assert.deepEqual(plain(settings.searchGroups("unmatched query", describe)), [])
})

test("theme remains available with the status strip off", () => {
  assert.equal(settings.spec("statusSurface").def, "bar")
  assert.deepEqual(plain(settings.spec("statusSurface").options), ["bar", "black", "glass", "liquid-glass"])
  assert.ok(!settings.needOf("statusSurface"))
  assert.ok(settings.GROUPS.look.find(g => g.id === "material").keys.includes("statusSurface"))
  assert.equal(t("opt_followSystem"), "Follow System")
})

test("desktop refraction is explicitly opt-in", () => {
  assert.equal(settings.spec("liquidRefraction").def, false)
  assert.equal(settings.normalize({statusSurface:"liquid-glass"}).liquidRefraction,false)
  assert.equal(settings.normalize({statusSurface:"liquid-glass",liquidRefraction:true}).liquidRefraction,true)
})


test("optional refraction points to upstream setup rather than providing commands", () => {
  const view = readFileSync(new URL("../SettingsView.qml", import.meta.url), "utf8")
  const guide = view.slice(view.indexOf("id: refractionSetupComp"), view.indexOf("id: actionsComp"))
  assert.match(guide, /Qt\.openUrlExternally\("https:\/\/wiki\.hypr\.land\/hyprland-plugins\/using-plugins\/"\)/)
  assert.match(guide, /Qt\.openUrlExternally\("https:\/\/github\.com\/zaregototsukai\/hyprliquid"\)/)
  assert.doesNotMatch(guide, /installCommands|hyprpm |execDetached/)
  assert.doesNotMatch(t("refraction_prereq"), /sudo |pacman /)
})
