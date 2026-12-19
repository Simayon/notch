.pragma library

function drives(text) {
  try {
    var rows = JSON.parse(text).blockdevices
    if (!Array.isArray(rows)) return null
    return rows.filter(function(row) {
      return row && row.type === "disk" && row.tran === "usb" && typeof row.kname === "string"
    }).map(function(row) { return row.kname })
  } catch (_) {
    return null
  }
}

function transition(previous, next) {
  if (!previous || !next) return ""
  if (next.some(function(name) { return previous.indexOf(name) < 0 })) return "usbAdded"
  return previous.some(function(name) { return next.indexOf(name) < 0 }) ? "usbRemoved" : ""
}

// Collapse duplicate event nodes to a USB port and role. A combined receiver
// can have both roles; one gesture per hotplug batch keeps the pill quiet.
function inputs(text) {
  var found = {}
  String(text).split(/\n\s*\n/).forEach(function(row) {
    var port = row.match(/^P: (.+?)\/\d+-\d+(?:\.\d+)*:\d+\.\d+\//m)
    if (!port || !/^N: input\/event\d+$/m.test(row) || !/^E: ID_BUS=usb$/m.test(row)) return
    if (/^E: ID_INPUT_KEYBOARD=1$/m.test(row)) found["keyboard:" + port[1]] = true
    if (/^E: ID_INPUT_MOUSE=1$/m.test(row)) found["mouse:" + port[1]] = true
  })
  return Object.keys(found)
}

function inputTransition(previous, next) {
  if (!previous || !next) return ""
  var added = next.filter(function(key) { return previous.indexOf(key) < 0 })
  var removed = previous.filter(function(key) { return next.indexOf(key) < 0 })
  var changed = added.length ? added : removed
  if (!changed.length) return ""
  var role = changed.some(function(key) { return key.startsWith("keyboard:") }) ? "keyboard" : "mouse"
  return role + (added.length ? "Added" : "Removed")
}
