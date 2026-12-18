.pragma library

// One timeline for the visual cue, independent of the focus timer.
var unfoldMs = 440
var finishMs = 1050
var checkMs = 520
var simpleOpenMs = 210
var simpleFinishMs = 670
function finishTime(style) {
  if (style === "simple") return simpleFinishMs
  if (style === "alarm-clock") return 850
  if (style === "pomodoro") return 720
  return finishMs
}

function iconFinish(style, progress) {
  var p = unit(progress)
  var ring = Math.sin(p * Math.PI)
  var shake = style === "alarm-clock" ? ring : 0
  var turn = style === "alarm-clock" ? 2 * Math.PI * ease(interval(p, 0, 0.75)) : 0
  return {
    x: 2.7 * shake * Math.sin(16 * Math.PI * p),
    y: style === "pomodoro" ? -5 * Math.sin(Math.PI * interval(p, 0, 0.70)) : 0,
    turn: turn + 0.18 * shake * Math.sin(12 * Math.PI * p),
    scale: style === "pomodoro" ? 1 + 0.14 * ring : 1,
    alpha: 1 - ease(interval(p, 0.72, 1))
  }
}
var release = 0.35

function unit(value) { return Math.max(0, Math.min(1, value)) }
function interval(value, from, to) { return unit((value - from) / (to - from)) }
function ease(t) { return t * t * (3 - 2 * t) }
function mix(a, b, t) { return a + (b - a) * t }

// A small axisymmetric drop, displayed in slow motion. The pendant
// is a reduced-order silhouette, not a Navier–Stokes fluid solver.
var water = { density: 998, tension: 0.072, radius: 0.0023, gravity: 9.81 }
var slow = 7.5
var capillaryOmega = Math.sqrt(8 * water.tension / (water.density * Math.pow(water.radius, 3))) / slow

function response(t, omega, damping) {
  var wd = omega * Math.sqrt(1 - damping * damping)
  return 1 - Math.exp(-damping * omega * t)
    * (Math.cos(wd * t) + damping * omega / wd * Math.sin(wd * t))
}
function opening(p) {
  if (p >= 1) return 1
  return response(unit(p) * unfoldMs / 1000, capillaryOmega, 0.79)
}
function completion(p, removedFraction) {
  var dt = Math.max(0, (p - release) * finishMs / 1000)
  var thinning = interval(p, 0.10, release)
  var recoil = p < release ? 0 : response(dt, capillaryOmega, 0.74)
  var remaining = p < release ? 1 : (1 - (removedFraction === undefined ? 0.38 : removedFraction))
    * (1 - unit(recoil))
  return {
    stretch: remaining < 0.006 ? 0 : remaining,
    neck: Math.max(0.005, Math.pow(1 - thinning, 2 / 3)),
    fill: 1 - ease(interval(p, release, 0.57)),
    label: 1 - ease(interval(p, 0.05, 0.27))
  }
}

function detached(elapsed, radius, gap, bubble) {
  // Convert SI acceleration to the same screen length/time units as the shape.
  var g = water.gravity * radius / water.radius / (slow * slow)
  var hit = Math.sqrt(2 * gap / g)
  var velocity = g * hit
  var t = Math.max(0, elapsed - hit)
  var airborne = elapsed < hit
  var travel = airborne ? 0.5 * g * elapsed * elapsed : gap
  var recoil = Math.exp(-17 * t) * Math.sin(capillaryOmega * t)
  var s = airborne ? 1 + 0.22 * Math.exp(-10 * elapsed) * Math.cos(capillaryOmega * elapsed)
    : Math.max(0.53, 1 - (bubble ? 0.19 : 0.98) * recoil)
  var bounce = bubble ? Math.max(0, 0.24 * velocity * t - 0.5 * g * t * t) : 0
  var fade = airborne ? 0 : ease(interval(t, bubble ? 0.12 : 0.025, bubble ? 0.24 : 0.34))
  return { travel: travel, hit: hit, bounce: bounce, airborne: airborne,
    rx: radius / Math.sqrt(s), ry: radius * s, alpha: 1 - fade, impactAge: t, pop: bubble ? 1 - fade : 1 }
}

// Capillary recoil after a drip: the pendant shortens as it widens,
// then rebounds against surface tension. The upstream ring is fixed.
function bodyResponse(age) {
  if (age < 0 || age >= rippleMs) return { depth: 1, width: 1, neck: 1 }
  var pulse = Math.exp(-age / 152) * Math.sin(age / 1000 * capillaryOmega * 0.82)
    * (1 - ease(interval(age, 340, rippleMs)))
  var depth = 1 - 0.19 * pulse
  return { depth: depth, width: 1 / Math.sqrt(depth), neck: 1 - 0.22 * pulse }
}

// Matching cubic segments keep the ring-end tangent fixed. The extended
// contour has a true neck, a low, rounded belly, and an unbroken outline.
function lowerHalf(radius, depth, extension, neck, widthScale, simple) {
  var r = radius, a = Math.PI * 0.28, end = Math.PI / 2
  var delta = (end - a) / 3, k = 4 / 3 * Math.tan(delta / 4) * r
  var circle = []
  for (var j = 0; j < 3; j++) {
    var u = a + delta * j, v = u + delta
    circle.push(r*Math.cos(u)-k*Math.sin(u), r+r*Math.sin(u)+k*Math.cos(u),
      r*Math.cos(v)+k*Math.sin(v), r+r*Math.sin(v)-k*Math.cos(v),
      j === 2 ? 0 : r*Math.cos(v), j === 2 ? 2*r : r+r*Math.sin(v))
  }
  var waist = r * 0.17 * neck
  var throatY = 2*r + depth * 0.23
  var belly = r * 0.80 * (widthScale || 1)
  var bellyY = 2*r + depth * 0.72
  var tip = 2*r + depth
  var lens = [
    circle[0], circle[1], waist, throatY-depth*0.16, waist, throatY,
    waist, throatY+depth*0.19, belly, bellyY-depth*0.22, belly, bellyY,
    belly, bellyY+depth*0.21, belly*0.56, tip, 0, tip
  ]
  if (simple) {
    // A short rounded extension, with no waist or simulated fluid.
    var x = r * 0.75, shoulder = 2*r - depth * 0.10, turn = tip - depth * 0.34
    lens = [circle[0], circle[1], x, shoulder - depth * 0.27, x, shoulder,
      x, shoulder+depth*0.22, x, turn-depth*0.22, x, turn,
      x, tip, x*0.56, tip, 0, tip]
  }
  var t = unit(extension)
  // The tip descends immediately; the flank narrows and gathers behind it.
  // Matching cubic segments keep landmarks and tangents continuous.
  var gather = t * t * (2 - t)
  return circle.map(function (v, i) {
    return mix(v, lens[i], i % 2 === 0 ? gather : extension)
  })
}

// Drip cadence is anchored to elapsed timer time, not the render loop.
var dripLeadMs = 670
var dripPinchMs = 208
var rippleMs = 450
function feedAt(totalMs, elapsedMs, depth) {
  if (!(totalMs > 0)) return { fill: 0, live: false, wait: -1 }
  var drops = totalMs <= 15000 ? 5 : Math.max(6, Math.min(18, Math.round(totalMs / 15000)))
  var step = totalMs / drops
  var elapsed = Math.max(0, Math.min(totalMs, elapsedMs))
  var i = Math.min(drops, Math.floor((elapsed + dripLeadMs) / step))
  var next = i < drops ? (i + 1) * step - dripLeadMs - elapsed : -1
  if (i <= 0) return { fill: 0, live: false, wait: next }
  var before = (i - 1) / drops
  var after = i / drops
  var p = elapsed - i * step + dripLeadMs
  var gap = Math.max(1, depth * (1 - before) - 10)
  var gravity = 730
  var flightMs = 1000 * Math.sqrt(2 * gap / gravity)
  var impactMs = dripPinchMs + flightMs
  var age = p - impactMs
  var landed = age >= 0
  var fall = Math.max(0, (p - dripPinchMs) / 1000)
  return { fill: mix(before, after, ease(interval(age, 0, 130))),
    live: p >= 0 && age < rippleMs, attached: p < dripPinchMs,
    airborne: p >= dripPinchMs && !landed, impactAge: age,
    neck: Math.pow(Math.max(0, 1 - p / dripPinchMs), 2 / 3),
    birth: ease(interval(p, 0, dripPinchMs)),
    fall: Math.min(gap, 0.5 * gravity * fall * fall), wait: next }
}

function rippleAt(x, age, scale) {
  if (age < 0 || age >= rippleMs) return 0
  var a = Math.abs(x), front = Math.min(1, age / 190)
  var wave = Math.cos((a - front) * 8) * Math.exp(-Math.pow((a - front) / 0.43, 2))
  var decay = Math.exp(-age / 170) * (1 - ease(interval(age, 365, rippleMs)))
  return 2.8 * scale * decay * wave
}

// One impact sends material sideways and up; it does not spawn a new effect
// until the falling body actually touches down.
function splashAt(age) {
  var pulse = Math.sin(Math.PI * interval(age, 0, 0.23))
  var beadTime = Math.max(0, age - 0.055)
  return {
    spread: 1 + 1.25 * pulse,
    rim: 0.98 * pulse,
    beadX: 0.85 + 7.1 * beadTime,
    beadLift: Math.max(0, 20 * beadTime - 95 * beadTime * beadTime),
    beadAlpha: ease(interval(age, 0.055, 0.095)) * (1 - ease(interval(age, 0.17, 0.30)))
  }
}
