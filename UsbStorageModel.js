.pragma library

function drives(text) {
  try {
    var rows = JSON.parse(text).blockdevices
    if (!Array.isArray(rows)) return null
    return rows.filter(function(row) {
      return row && row.type === "disk" && row.tran === "usb" && typeof row.kname === "string"
    }).map(function(row) {
      var bytes = Number(row.size)
      return { name: row.kname, bytes: Number.isSafeInteger(bytes) && bytes > 0 ? bytes : 0 }
    })
  } catch (_) {
    return null
  }
}

function transition(previous, next) {
  if (!previous || !next) return null
  var added = next.find(function(drive) {
    return !previous.some(function(old) { return old.name === drive.name })
  })
  if (added) return { kind: "usbAdded", bytes: added.bytes }
  return previous.some(function(drive) {
    return !next.some(function(now) { return now.name === drive.name })
  }) ? { kind: "usbRemoved", bytes: 0 } : null
}

// Marketed drive capacity uses decimal units, not free space or KiB.
function capacity(bytes) {
  if (!Number.isSafeInteger(bytes) || bytes <= 0) return ""
  var units = ["B", "KB", "MB", "GB", "TB", "PB"]
  var unit = 0
  var size = bytes
  while (size >= 1000 && unit < units.length - 1) { size /= 1000; unit++ }
  var places = unit < 2 || size >= 100 ? 0 : 1
  return Number(size.toFixed(places)) + " " + units[unit]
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
