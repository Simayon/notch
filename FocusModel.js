.pragma library

var testDurationMs = 10000

// Deadline-based Pomodoro. The UI supplies time; no polling or side effects.
// Matches the native desktop cycle: breaks follow focus automatically,
// the next focus waits, and skipping preserves running/paused state.
function lengths(cfg) {
  return { focus: cfg.focusMinutes, break: cfg.breakMinutes,
    longBreak: cfg.longBreakMinutes, every: cfg.longBreakEvery }
}

function create(l) {
  return { phase: "focus", rounds: 0, running: false, started: false, deadline: 0,
    leftMs: l.focus * 60000, totalMs: l.focus * 60000 }
}

function remaining(s, now) {
  return Math.max(0, s.running ? s.deadline - now : s.leftMs)
}

function copy(s) {
  var out = { phase: s.phase, rounds: s.rounds, running: s.running, started: s.started === true,
    deadline: s.deadline, leftMs: s.leftMs, totalMs: s.totalMs }
  if (s.testRun) out.testRun = true
  return out
}

function toggle(s, now) {
  var out = copy(s)
  out.leftMs = remaining(s, now)
  out.running = !s.running
  out.started = true
  out.deadline = out.running ? now + out.leftMs : 0
  return out
}

function active(s) {
  // A just-paused session can still have its entire duration remaining.
  return s.testRun === true || s.running || s.started || s.phase !== "focus" || s.leftMs !== s.totalMs
}

// Starting a focus selection is one model transition, so an asynchronous
// settings refresh cannot make the first deadline use the previous length.
function startFocus(s, minutes, now) {
  var n = Number(minutes)
  if (active(s) || !isFinite(n) || Math.floor(n) !== n || n < 1 || n > 120) return s
  var out = copy(s)
  out.phase = "focus"
  out.totalMs = n * 60000
  out.leftMs = out.totalMs
  out.running = true
  out.started = true
  out.deadline = now + out.totalMs
  return out
}

function startTest(s, now) {
  if (active(s)) return s
  var out = copy(s)
  out.testRun = true
  out.totalMs = out.leftMs = testDurationMs
  out.running = true
  out.started = true
  out.deadline = now + out.totalMs
  return out
}

function advance(s, now, l) {
  if (s.testRun) {
    var idle = create(l)
    idle.rounds = s.rounds
    return idle
  }
  var out = copy(s)
  if (s.phase === "focus") {
    out.rounds++
    out.phase = out.rounds >= l.every ? "longBreak" : "break"
  } else {
    if (s.phase === "longBreak") out.rounds = 0
    out.phase = "focus"
    out.running = false
  }
  out.started = out.running
  out.totalMs = l[out.phase] * 60000
  out.leftMs = out.totalMs
  out.deadline = out.running ? now + out.totalMs : 0
  return out
}

function finish(s, now, l) {
  if (!s.running || now < s.deadline) return s
  // After suspend, provide a full break instead of replaying missed rounds.
  return advance(s, Math.max(s.deadline, now - 1000), l)
}

function resize(s, l) {
  if (s.testRun || s.running || s.started || s.leftMs !== s.totalMs) return s
  var out = copy(s)
  out.totalMs = l[out.phase] * 60000
  out.leftMs = out.totalMs
  return out
}
