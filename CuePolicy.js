.pragma library

// A cue is a short visual interruption, separate from the state it describes.
// Lower priority cues are consumed when suppressed; callers keep their state
// in the existing models so the expanded view remains complete.
var PRIORITY = {
  routine: 0,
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
  if (cue.quiet && String(cue.kind) !== "batteryCritical")
    return { state: { active: active, seen: nextSeen }, result: "quiet" }
  var incoming = {
    id: id,
    kind: String(cue.kind),
    priority: priority(String(cue.kind)),
    until: Number(cue.duration) > 0 ? now + Number(cue.duration) : Infinity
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
