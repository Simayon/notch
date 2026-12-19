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
