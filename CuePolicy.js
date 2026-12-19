.pragma library

// A cue is a short visual interruption, separate from the state it describes.
// Lower priority cues are consumed when suppressed; callers keep their state
// in the existing models so the expanded view remains complete.
var PRIORITY = {
  routine: 0,
  osdControl: 0.25,
  usbAdded: 0.5,
  usbRemoved: 0.5,
  mouseAdded: 0.5,
  mouseRemoved: 0.5,
  keyboardAdded: 0.5,
  keyboardRemoved: 0.5,
  focusComplete: 1,
  downloadComplete: 2,
  agentWaiting: 3,
  batteryCritical: 4
}

function empty() { return { active: null, seen: [] } }

function priority(kind) {
  return Object.prototype.hasOwnProperty.call(PRIORITY, kind) ? PRIORITY[kind] : PRIORITY.routine
}

function kindForReason(reason, payload) {
  if (reason === "osd" && payload?.directControl === true) return "osdControl"
  return reason === "batteryLow" || Object.prototype.hasOwnProperty.call(PRIORITY, reason) ? reason : "routine"
}

function allowedWhileQuiet(kind) {
  return kind === "batteryCritical" || kind === "osdControl"
}

function remember(seen, id) {
  if (!id || seen.indexOf(id) !== -1) return seen
  var next = seen.concat([id])
  return next.length > 256 ? next.slice(next.length - 256) : next
}

// Returns { state, result }, where result is accepted, refreshed, suppressed,
// duplicate or invalid. A suppressed cue is not queued for later replay.
function offer(state, cue, now) {
  var prior = state || empty()
  if (!cue || !cue.kind || !isFinite(Number(now)))
    return { state: prior, result: "invalid" }

  var id = String(cue.id || "")
  var seen = prior.seen || []
  if (id && seen.indexOf(id) !== -1)
    return { state: prior, result: "duplicate" }

  var active = prior.active && prior.active.until > now ? prior.active : null
  var nextSeen = remember(seen, id)
  if (cue.quiet && !allowedWhileQuiet(String(cue.kind)))
    return { state: { active: active, seen: nextSeen }, result: "quiet" }
  var duration = Math.max(0, Number(cue.duration) || 0)
  var incoming = {
    id: id,
    kind: String(cue.kind),
    channel: cue.channel === "center" ? "center" : "peek",
    reason: String(cue.reason ?? cue.kind),
    payload: cue.payload ?? null,
    priority: priority(String(cue.kind)),
    duration: duration,
    until: duration > 0 ? now + duration : Infinity
  }

  if (active && active.kind === incoming.kind && !id) {
    incoming.id = active.id
    return { state: { active: incoming, seen: nextSeen }, result: "refreshed" }
  }
  // An unplug can arrive during the short plug-in cue. Show the latest state.
  if (active && active.priority === PRIORITY.usbAdded && incoming.priority === PRIORITY.usbAdded)
    return { state: { active: incoming, seen: nextSeen }, result: "accepted" }
  if (active && incoming.priority <= active.priority)
    return { state: { active: active, seen: nextSeen }, result: "suppressed" }

  return { state: { active: incoming, seen: nextSeen }, result: "accepted" }
}

function clear(state, id) {
  var prior = state || empty()
  if (!prior.active || (id && prior.active.id !== id)) return prior
  return { active: null, seen: prior.seen || [] }
}

function current(state, now) {
  var active = state && state.active
  return active && active.until > now ? active : null
}


// An action hover extends the actual policy deadline as well as the visual;
// the held notification still yields to higher-priority cues during the hold.
function expire(state, now, actionHeld) {
  var active = state && state.active
  if (!active || active.until > now) return state
  if (actionHeld && active.channel === "peek" && active.reason === "notification" && active.duration > 0)
    return { active: Object.assign({}, active, { until: now + active.duration }), seen: state.seen || [] }
  return clear(state)
}

// Notification history survives an interruption, but queued glances never
// replay after a prioritized cue or the end of a center cue.
function notificationTransition(previous, next, quiet) {
  if (quiet) return "consume"
  if (!next) return previous?.channel === "center" ? "consume" : "advance"
  if (next.channel === "center") return "consume"
  if (next.reason === "notification") return "keep"
  if (next.priority > PRIORITY.usbAdded) return "consume"
  return "return"
}
