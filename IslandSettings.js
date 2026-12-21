.pragma library

// Every setting the island reads from its entry in shell.json, in one place:
// the service normalizes the raw entry with it (anything invalid falls back
// to its default), the settings page draws its form from it, and
// manifest.json carries a copy for Omarchy's registry (toManifestSchema).
//
// type: "bool" | "enum" | "int" | "string" | "tristate" (unset/true/false)
//       | "weekday" (unset/1..7) | "cities" ([{name, zone}])

var DEFAULT_SECTION = "look"
var NAV_SECTIONS = ["look", "appearance", "features", "advanced"]
var PAGE_LINKS = {
  look: ["corner"],
  features: ["media", "focus", "notify", "agenda", "world"],
  advanced: ["general", "open", "bar", "system"]
}
var SECTIONS = NAV_SECTIONS.concat(PAGE_LINKS.look, PAGE_LINKS.features, PAGE_LINKS.advanced)

function parentPage(section) {
  return NAV_SECTIONS.find(function(page) { return (PAGE_LINKS[page] || []).includes(section) }) || ""
}

function pageGroups(section, showMore) {
  return (GROUPS[section] || []).filter(function(group) { return showMore || !group.advanced })
}


var SCHEMA = [
  { key: "language", type: "enum", options: ["", "en", "es", "pt"], def: "", section: "general" },
  { key: "defaultPage", type: "enum", options: ["home", "focus", "calendar", "world"], def: "home", section: "general" },
  { key: "calendarFirst", type: "bool", def: false, section: "general" },
  { key: "showMedia", type: "bool", def: true, section: "general" },
  { key: "lyrics", type: "bool", def: false, section: "general" },
  { key: "lyricsPeek", type: "bool", def: false, section: "general" },
  { key: "openLyrics", type: "bool", def: true, section: "general" },
  { key: "textAlign", type: "enum", options: ["center", "left"], def: "center", section: "general" },
  { key: "songText", type: "enum", options: ["title-artist", "artist-title", "title", "artist"], def: "title-artist", section: "general" },
  { key: "showTimer", type: "bool", def: true, section: "general" },
  { key: "showDock", type: "bool", def: true, section: "general" },

  { key: "openWidth", type: "int", min: 420, max: 960, step: 10, def: 560, section: "look" },
  { key: "blur", type: "bool", def: true, section: "look" },
  { key: "animations", type: "bool", def: true, section: "look" },
  { key: "floating", type: "bool", def: false, section: "look" },
  { key: "statusStrip", type: "bool", def: false, section: "look" },
  { key: "motionStyle", type: "enum", options: ["liquid", "soft", "minimal"], def: "liquid", section: "look" },
  { key: "lyricsSide", type: "enum", options: ["right", "left"], def: "right", section: "look" },
  { key: "monitor", type: "string", def: "*", section: "look" },
  { key: "cornerMode", type: "bool", def: false, section: "look" },
  { key: "cornerPosition", type: "enum", options: ["auto", "top-left", "top-right", "bottom-left", "bottom-right"], def: "auto", section: "corner" },
  { key: "cornerDroplet", type: "bool", def: false, section: "corner" },
  { key: "cornerStyle", type: "enum", options: ["smart", "dashboard", "rings", "triangle", "rounded-square"], def: "smart", section: "corner" },
  { key: "cornerExpand", type: "enum", options: ["side", "list"], def: "side", section: "corner" },
  { key: "cornerLyrics", type: "enum", options: ["center", "above", "lyrics-top"], def: "center", section: "corner" },
  { key: "cornerSize", type: "enum", options: ["small", "regular", "large"], def: "regular", section: "corner" },
  { key: "cornerLabel", type: "bool", def: true, section: "corner" },
  { key: "cornerClick", type: "enum", options: ["panel", "notifications"], def: "panel", section: "corner" },
  { key: "cornerHold", type: "int", min: 0, max: 2000, step: 100, def: 400, section: "corner" },
  { key: "cornerMarginX", type: "int", min: 0, max: 80, step: 2, def: 0, section: "corner" },
  { key: "cornerMarginY", type: "int", min: 0, max: 80, step: 2, def: 0, section: "corner" },
  { key: "ringBattery", type: "bool", def: true, section: "corner" },
  { key: "ringActivity", type: "bool", def: false, section: "corner" },
  { key: "ringVolume", type: "bool", def: false, section: "corner" },
  { key: "downloadPopout", type: "bool", def: false, section: "corner" },
  { key: "ringCount", type: "bool", def: true, section: "corner" },
  { key: "ringBluetooth", type: "bool", def: true, section: "corner" },
  { key: "ringWifi", type: "bool", def: true, section: "corner" },
  { key: "statusBattery", type: "enum", options: ["inside", "beside"], def: "inside", section: "look" },
  { key: "statusAlerts", type: "enum", options: ["badge", "bell"], def: "badge", section: "look" },
  { key: "statusSurface", type: "enum", options: ["bar", "black", "glass", "liquid-glass"], def: "bar", section: "look" },
  { key: "glassTransparency", type: "int", min: 0, max: 100, step: 5, def: 42, section: "look" },
  { key: "liquidTransparency", type: "int", min: 0, max: 100, step: 5, def: 100, section: "look" },
  { key: "liquidPanelTint", type: "int", min: 0, max: 100, step: 5, def: 100, section: "look" },
  { key: "liquidRim", type: "int", min: 0, max: 100, step: 5, def: 65, section: "look" },
  { key: "liquidRefraction", type: "bool", def: false, section: "look" },
  { key: "liquidLegibility", type: "bool", def: true, section: "look" },
  { key: "statusOrder", type: "string", def: "wifi speed bluetooth clock alerts volume caps battery", section: "look" },
  { key: "statusSpeed", type: "enum", options: ["always", "transfer", "hover", "off"], def: "transfer", section: "look" },
  { key: "statusFullscreen", type: "enum", options: ["all", "critical", "off"], def: "all", section: "look" },
  { key: "statusPreview", type: "enum", options: ["normal", "icon", "app", "custom"], def: "normal", section: "notify" },
  { key: "statusPrivate", type: "string", def: "", section: "notify" },
  { key: "idleNotch", type: "enum", options: ["off", "notch", "icon", "hour", "day", "battery"], def: "notch", section: "look" },
  { key: "idleIcon", type: "string", def: "glasses", section: "look" },
  { key: "idleIconTint", type: "enum", options: ["auto", "on", "off"], def: "auto", section: "look" },
  { key: "idleMotion", type: "bool", def: true, section: "look" },

  { key: "clock", type: "bool", def: true, section: "open" },
  { key: "clockClick", type: "enum", options: ["pin", "calendar", "notifications", "omarchy"], def: "calendar", section: "open" },
  { key: "anchor", type: "enum", options: ["clock", "widget", "center"], def: "clock", section: "open" },
  { key: "clockWidth", type: "int", min: 60, max: 400, step: 10, def: 120, section: "open" },
  { key: "hoverOpen", type: "bool", def: true, section: "open" },
  { key: "keyboard", type: "bool", def: true, section: "open" },
  { key: "hoverDelay", type: "int", min: 0, max: 600, step: 20, def: 120, section: "open" },
  { key: "peekDuration", type: "int", min: 1000, max: 10000, step: 500, def: 3500, section: "open" },

  { key: "toggles", type: "enum", options: ["island", "both", "bar"], def: "island", section: "bar" },
  { key: "barClicks", type: "bool", def: true, section: "bar" },
  { key: "widgetIcon", type: "bool", def: false, section: "bar" },

  { key: "units", type: "enum", options: ["metric", "imperial"], def: "metric", section: "world" },
  { key: "weather", type: "bool", def: false, section: "world" },
  { key: "forecast", type: "bool", def: true, section: "world" },
  { key: "hour24", type: "tristate", def: null, section: "world" },
  { key: "cities", type: "cities", def: [], section: "world" },

  { key: "weekStart", type: "weekday", def: null, section: "agenda" },
  { key: "reminderLead", type: "int", min: 0, max: 120, step: 5, def: 10, section: "agenda" },
  { key: "icsSources", type: "string", def: "", section: "agenda" },
  { key: "icsRefresh", type: "int", min: 5, max: 240, step: 5, def: 15, section: "agenda" },
  { key: "agendaCommand", type: "string", def: "", section: "agenda" },

  { key: "focusMinutes", type: "int", min: 1, max: 120, step: 1, def: 25, section: "focus" },
  { key: "breakMinutes", type: "int", min: 1, max: 30, step: 1, def: 5, section: "focus" },
  { key: "longBreakMinutes", type: "int", min: 5, max: 60, step: 5, def: 15, section: "focus" },
  { key: "longBreakEvery", type: "int", min: 2, max: 8, step: 1, def: 4, section: "focus" },
  { key: "focusFinish", type: "enum", options: ["simple", "alarm-clock", "pomodoro", "splash", "bubble-pop"], def: "simple", section: "focus" },
  { key: "defaultGlance", type: "enum", options: ["auto", "unread", "now-playing", "focus-timer"], def: "auto", section: "look" },
  { key: "mediaPreset", type: "enum", options: ["sleeve", "compact"], def: "sleeve", section: "look" },

  { key: "notifyBody", type: "bool", def: true, section: "notify" },
  { key: "notifyPeekDuration", type: "int", min: 2000, max: 15000, step: 500, def: 6000, section: "notify" },
  { key: "notifyHistory", type: "bool", def: true, section: "notify" },
  { key: "notifyHistoryLimit", type: "int", min: 20, max: 500, step: 20, def: 100, section: "notify" },
  { key: "notifyBadge", type: "bool", def: true, section: "notify" },
  { key: "notifyKeyboardIdle", type: "int", min: 3000, max: 30000, step: 1000, def: 10000, section: "notify" },

  { key: "notifications", type: "enum", options: ["off", "island"], def: "off", section: "system" },
  { key: "osd", type: "bool", def: false, section: "system" },
  { key: "criticalBatteryPercent", type: "int", min: 5, max: 20, step: 1, def: 15, section: "system" },
  { key: "battery", type: "bool", def: true, section: "system" },
  { key: "privacyDots", type: "bool", def: true, section: "system" },
  { key: "privacyPeek", type: "bool", def: true, section: "system" },
  { key: "agents", type: "bool", def: true, section: "system" },
  { key: "agentPeek", type: "bool", def: true, section: "system" },
  { key: "agentPeekDuration", type: "int", min: 2000, max: 15000, step: 500, def: 5000, section: "system" },
  { key: "agentDot", type: "bool", def: true, section: "system" },
  { key: "agentHatStyle", type: "enum", options: ["agent", "angel-ring"], def: "agent", section: "system" },
  { key: "agentStale", type: "int", min: 10, max: 480, step: 10, def: 120, section: "system" }
]

// ---- How the settings page lays the schema out (nothing here is stored) ----

// Nerd Font glyphs for the sidebar.
var SECTION_ICONS = {
  general: String.fromCodePoint(0xF0493), look: String.fromCodePoint(0xF03D8),
  appearance: String.fromCodePoint(0xF03D8), features: String.fromCodePoint(0xF0645),
  advanced: String.fromCodePoint(0xF0493),
  media: String.fromCodePoint(0xF0387), corner: String.fromCodePoint(0xF0E8F), open: String.fromCodePoint(0xF0CFD), bar: String.fromCodePoint(0xF0379),
  world: String.fromCodePoint(0xF059F), agenda: String.fromCodePoint(0xF00ED),
  focus: String.fromCodePoint(0xF051B), notify: String.fromCodePoint(0xF009A),
  system: String.fromCodePoint(0xF061A)
}

// Each section as titled cards. A key starting with "@" is a special block
// the page draws itself (a live preview, the actions).
var GROUPS = {
  look: [
    { id: "layout", keys: ["@layoutSetup", "@monitorSetup"] },
    { id: "cplace", keys: ["cornerPosition", "cornerStyle", "@cornerPreview"] }
  ],
  appearance: [
    { id: "material", keys: ["statusSurface", "glassTransparency", "liquidTransparency", "liquidPanelTint"] },
    { id: "motion", keys: ["motionStyle"] },
    { id: "glassDetails", advanced: true, keys: ["liquidRim", "liquidLegibility", "blur", "liquidRefraction", "@refractionSetup"] },
    { id: "idle", advanced: true, keys: ["idleNotch", "idleIcon", "idleIconTint", "idleMotion", "animations"] }
  ],
  features: [],
  advanced: [],
  corner: [
    { id: "cdroplet", keys: ["@cornerEntry", "cornerExpand", "cornerClick", "cornerSize", "defaultGlance"] },
    { id: "cplace", advanced: true, keys: ["cornerMode", "cornerDroplet", "cornerMarginX", "cornerMarginY", "cornerHold", "downloadPopout", "cornerLabel"] },
    { id: "crings", advanced: true, keys: ["ringBattery", "ringWifi", "ringBluetooth", "ringCount", "ringVolume"] }
  ],
  media: [
    { id: "nowPlaying", keys: ["showMedia", "mediaPreset", "@mediaPreview"] },
    { id: "lyricsSettings", keys: ["lyrics", "lyricsPeek", "cornerLyrics"] },
    { id: "formatting", advanced: true, keys: ["songText", "textAlign", "openLyrics", "lyricsSide"] }
  ],
  focus: [
    { id: "timer", keys: ["focusMinutes", "breakMinutes", "focusFinish", "ringActivity"] },
    { id: "cycles", advanced: true, keys: ["longBreakMinutes", "longBreakEvery"] }
  ],
  notify: [
    { id: "takeover", keys: ["notifications"] },
    { id: "show", keys: ["notifyBadge", "statusPreview"] },
    { id: "history", keys: ["notifyHistory"] },
    { id: "notificationDetails", advanced: true, keys: ["notifyBody", "notifyPeekDuration", "notifyKeyboardIdle", "notifyHistoryLimit", "statusPrivate"] }
  ],
  world: [
    { id: "time", keys: ["hour24", "cities"] },
    { id: "weather", keys: ["weather", "units", "forecast"] }
  ],
  agenda: [
    { id: "calendar", keys: ["weekStart", "icsSources"] },
    { id: "reminders", keys: ["reminderLead"] },
    { id: "calendarDetails", advanced: true, keys: ["icsRefresh", "agendaCommand"] }
  ],
  general: [
    { id: "start", keys: ["language", "defaultPage"] },
    { id: "panel", keys: ["calendarFirst", "showTimer", "showDock", "openWidth", "floating"] }
  ],
  open: [
    { id: "opening", keys: ["hoverOpen", "hoverDelay", "keyboard", "peekDuration"] },
    { id: "clock", keys: ["clock", "clockClick", "anchor", "clockWidth"] }
  ],
  bar: [
    { id: "bar", keys: ["toggles", "barClicks", "widgetIcon"] },
    { id: "strip", keys: ["statusStrip", "statusOrder", "statusSpeed", "statusBattery", "statusAlerts", "statusFullscreen"] }
  ],
  system: [
    { id: "takeover", keys: ["osd"] },
    { id: "indicators", keys: ["battery", "criticalBatteryPercent", "privacyDots", "privacyPeek"] },
    { id: "agents", keys: ["agents", "agentPeek", "agentPeekDuration", "agentDot", "agentHatStyle", "agentStale"] },
    { id: "actions", keys: ["@systemActions"] }
  ]
}

// Search the pages people actually see, rather than the schema's storage
// categories. A control shared by two pages gets one result per search.
function searchGroups(query, describe) {
  var words = String(query || "").toLowerCase().trim().split(/\s+/).filter(Boolean)
  if (!words.length) return []
  var seen = {}
  var out = []
  SECTIONS.forEach(function(section) {
    var keys = []
    GROUPS[section].forEach(function(group) {
      group.keys.forEach(function(key) {
        if (seen[key] || (key[0] === "@" && !["@layoutSetup", "@monitorSetup", "@refractionSetup"].includes(key))) return
        var label = String(describe(key, section)).toLowerCase()
        if (!words.every(function(word) { return label.indexOf(word) >= 0 })) return
        seen[key] = true
        keys.push(key)
      })
    })
    if (keys.length) out.push({ section: section, keys: keys })
  })
  return out
}

// A setting that only does something while another one is set: shown dimmed,
// with a note, until then. value defaults to true.
var NEEDS = {
  mediaPreset: { key: "showMedia" }, songText: { key: "showMedia" }, textAlign: { key: "showMedia" },
  lyrics: { key: "showMedia" }, lyricsPeek: { key: "showMedia" }, openLyrics: { key: "showMedia" },
  statusOrder: { key: "statusStrip" },
  statusSpeed: { key: "statusStrip" }, statusFullscreen: { key: "statusStrip" },
  lyricsSide: { key: "statusStrip" }, cornerMode: { key: "statusStrip" },
  cornerPosition: { key: "cornerMode" }, cornerLyrics: { key: "cornerMode" }, cornerDroplet: { key: "cornerMode" },
  cornerStyle: { key: "cornerDroplet" }, cornerExpand: { key: "cornerDroplet" },
  downloadPopout: { key: "cornerDroplet" },
  cornerSize: { key: "cornerDroplet" }, cornerClick: { key: "cornerDroplet" }, cornerLabel: { key: "cornerStyle", value: "smart" }, cornerHold: { key: "cornerDroplet" },
  ringBattery: { key: "cornerStyle", value: "rings" }, ringActivity: { key: "cornerStyle", value: "rings" },
  ringVolume: { key: "cornerStyle", value: "rings" }, ringBluetooth: { key: "cornerStyle", value: "rings" },
  ringWifi: { key: "cornerStyle", value: "rings" }, ringCount: { key: "cornerStyle", value: "rings" },
  forecast: { key: "weather" }, units: { key: "weather" },
  notifyHistoryLimit: { key: "notifyHistory" },
  notifyBody: { key: "notifications", value: "island" }, notifyBadge: { key: "notifications", value: "island" },
  notifyPeekDuration: { key: "notifications", value: "island" }, notifyKeyboardIdle: { key: "notifications", value: "island" },
  notifyHistory: { key: "notifications", value: "island" },
  agentPeek: { key: "agents" }, agentPeekDuration: { key: "agents" }, agentDot: { key: "agents" }, agentHatStyle: { key: "agentDot" }, agentStale: { key: "agents" }
}

function needOf(key) {
  var n = NEEDS[key]
  return n ? { key: n.key, value: n.value === undefined ? true : n.value } : null
}

var ZONE_ID = /^[A-Za-z_]+(\/[A-Za-z0-9_+\-]+)*$/

function spec(key) {
  for (var i = 0; i < SCHEMA.length; i++) if (SCHEMA[i].key === key) return SCHEMA[i]
  return null
}

function inSection(section) {
  return SCHEMA.filter(function(s) { return s.section === section })
}

function asBool(v) {
  if (v === true || v === "true") return true
  if (v === false || v === "false") return false
  return undefined
}

// [{name, zone}] from an array of such objects or from "Name|Zone, ..."
// text (the format the settings field and elsewhen's legacy `zones` use).
function parseCities(raw) {
  var list = []
  if (Array.isArray(raw)) {
    list = raw
  } else if (raw && typeof raw === "object" && typeof raw.length === "number") {
    // A list handed through a QML signal's `var` arrives as a sequence
    // that isn't a JS array.
    list = Array.prototype.slice.call(raw)
  } else if (typeof raw === "string") {
    list = raw.split(/[,\n]/).map(function(part) {
      var bits = part.split("|")
      return bits.length > 1 ? { name: bits[0], zone: bits[1] } : { name: "", zone: bits[0] }
    })
  }
  var out = []
  for (var i = 0; i < list.length; i++) {
    var c = list[i]
    if (!c || typeof c !== "object") continue
    var zone = String(c.zone || c.id || "").trim()
    if (zone === "" || !ZONE_ID.test(zone)) continue
    var name = String(c.name || c.label || "").trim()
    if (name === "") name = zone.split("/").pop().replace(/_/g, " ")
    out.push({ name: name, zone: zone })
  }
  return out
}

function citiesText(cities) {
  return (cities || []).map(function(c) { return c.name + "|" + c.zone }).join(", ")
}

function normalizeOne(s, v) {
  switch (s.type) {
    case "bool": {
      var b = asBool(v)
      return b === undefined ? s.def : b
    }
    case "enum":
      if (s.key === "cornerExpand" && v === "down") v = "list"
      return s.options.indexOf(v) !== -1 ? v : s.def
    case "int": {
      var n = parseInt(v, 10)
      if (isNaN(n)) return s.def
      if (s.key === "openWidth") n = Math.round(n / s.step) * s.step
      return Math.max(s.min, Math.min(s.max, n))
    }
    case "string":
      return v === undefined || v === null ? s.def : String(v)
    case "tristate": {
      var t = asBool(v)
      return t === undefined ? null : t
    }
    case "weekday": {
      var d = parseInt(v, 10)
      return isNaN(d) || d < 1 || d > 7 ? null : d
    }
    case "cities":
      return parseCities(v)
  }
  return s.def
}

// The raw shell.json entry → a complete settings object. Unknown keys are
// dropped here (they stay untouched in shell.json).
function normalize(raw) {
  var src = raw && typeof raw === "object" ? raw : {}
  var out = {}
  for (var i = 0; i < SCHEMA.length; i++) out[SCHEMA[i].key] = normalizeOne(SCHEMA[i], src[SCHEMA[i].key])
  return out
}

function isDefault(key, value) {
  var s = spec(key)
  if (!s) return false
  return JSON.stringify(normalizeOne(s, value)) === JSON.stringify(s.def)
}

// The entry to write after changing `key`: the raw entry as it is (unknown
// keys kept), the new value normalized, and defaults left out so shell.json
// only holds what was actually changed.
function withValue(raw, key, value, id) {
  var entry = { id: id }
  var src = raw && typeof raw === "object" ? raw : {}
  for (var k in src) if (k !== "id") entry[k] = src[k]
  var s = spec(key)
  var v = s ? normalizeOne(s, value) : value
  if (s && isDefault(key, v)) delete entry[key]
  else entry[key] = v
  return entry
}

// One visible Motion choice, without changing the two legacy stored keys.
function withMotion(raw, mode, id) {
  if (!["off", "liquid", "soft", "minimal"].includes(mode)) return null
  var entry = withValue(raw, "animations", mode !== "off", id)
  return mode === "off" ? entry : withValue(entry, "motionStyle", mode, id)
}

// Layout presets only change the settings they need, including on upgrades.
var LAYOUTS = {
  clock: { cornerMode: false, floating: false, statusStrip: false, clock: true, anchor: "clock" },
  corner: { cornerMode: true, floating: true, statusStrip: true, cornerDroplet: true, cornerStyle: "rings" }
}

function applyLayout(raw, mode, id) {
  var preset = mode === "clock" || mode === "corner" ? LAYOUTS[mode] : null
  if (!preset) return null
  var entry = raw, undo = {}
  var keys = Object.keys(preset)
  for (var i = 0; i < keys.length; i++) {
    var key = keys[i]
    undo[key] = { present: Object.prototype.hasOwnProperty.call(raw, key), value: raw[key] }
    entry = withValue(entry, key, preset[key], id)
  }
  return { entry: entry, undo: undo }
}

function undoLayout(raw, undo, id) {
  var entry = { id: id }
  for (var k in raw) if (k !== "id") entry[k] = raw[k]
  for (var key in undo) {
    if (undo[key].present) entry[key] = undo[key].value
    else delete entry[key]
  }
  return entry
}

// Preserve multi-screen behavior on upgrades. A missing pinned connector
// falls back to the stable first connector, not the last focused window.
function monitorTargets(names, selected) {
  var sorted = names.slice().sort()
  if (selected === "*") return sorted
  if (sorted.indexOf(selected) !== -1) return [selected]
  return sorted.length ? [sorted[0]] : []
}

// Only the island's own keys are dropped; anything else in the entry stays.
function withoutOwnKeys(raw, id) {
  var entry = { id: id }
  var src = raw && typeof raw === "object" ? raw : {}
  for (var k in src) if (k !== "id" && !spec(k)) entry[k] = src[k]
  return entry
}

// barWidget.defaults / barWidget.schema for manifest.json, in the shape
// Omarchy's first-party widgets use. label(key) gives the English label.
function toManifestSchema(label) {
  var defaults = {}, schema = []
  for (var i = 0; i < SCHEMA.length; i++) {
    var s = SCHEMA[i]
    // Unset (null, [], or "" for the language) means "decide on the fly",
    // which has no value to show.
    var hasDefault = s.def !== null && !(Array.isArray(s.def) && s.def.length === 0)
      && !(s.type === "enum" && s.def === "")
    if (hasDefault) defaults[s.key] = s.def
    var type = s.type === "bool" || s.type === "tristate" ? "boolean"
      : (s.type === "int" || s.type === "weekday" ? "integer"
        : (s.type === "enum" ? "enum" : "string"))
    // cities is a list in shell.json, but "Name|Zone, …" text is read too,
    // and that's what a generic editor can offer.
    var item = { key: s.key, type: type, label: label ? label(s.key) : s.key }
    if (s.options) item.options = s.options.filter(function(o) { return o !== "" })
    if (s.type === "int") { item.min = s.min; item.max = s.max; item.step = s.step }
    if (s.type === "weekday") { item.min = 1; item.max = 7 }
    if (hasDefault) item.defaultValue = s.def
    schema.push(item)
  }
  return { defaults: defaults, schema: schema }
}
