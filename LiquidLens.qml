import QtQuick
import qs.Commons
import qs.Commons as Commons
import "IslandModel.js" as IslandModel
import "FocusMotion.js" as Motion

// Floating closed state: a compact status ring that pulls its own lower
// contour into the focus timer lens. The canvas is display-only and adds no
// pointer region; the existing bar hit zones remain in control.
Item {
  id: root

  required property var island
  property bool docked: false
  property bool showCornerActivity: true
  property bool inverted: false
  property real ringSize: Style.space(52)
  property real crown: docked ? Style.space(8) : 0
  property color surface: Commons.Color.bar.background
  property color outline: Commons.Color.bar.text
  property real outlineWidth: 1
  property color liquid: Commons.Color.accent
  property color countColor: Commons.Color.bar.text
  readonly property bool silent: island.doNotDisturb
  property real restore: 1
  onSilentChanged: {
    restoreColors.stop()
    if (silent) restore = 0
    else if (island.animate) restoreColors.start()
    else restore = 1
  }
  NumberAnimation {
    id: restoreColors
    target: root
    property: "restore"
    to: 1
    duration: 240
    easing.type: Easing.OutCubic
  }
  onRestoreChanged: shape.requestPaint()
  property real now: Date.now()
  readonly property bool timerActive: island.timerActive && (!docked || showCornerActivity)
  readonly property bool timerRunning: island.timerRunning
  readonly property bool lensVisible: docked && showCornerActivity && (timerActive || finishing)
  readonly property real remainingSeconds: island.timerRemaining
  FocusDisplayDemand {
    island: root.island
    wanted: root.visible && root.opacity > 0 && root.timerActive && (!root.docked || (root.lensVisible && !root.finishing))
  }
  readonly property real fill: timerActive && island.timerTotal > 0
    ? Motion.unit(1 - remainingSeconds / island.timerTotal) : 0
  readonly property bool finishing: (!docked || showCornerActivity) && !!island.focusFinish && island.centerCueKind === "focusComplete" && island.animate
  readonly property string focusStyle: finishing ? island.focusFinish.style : (island.cfg.focusFinish ?? "simple")
  // Retain the stored "simple" key for existing installs.
  readonly property bool simple: focusStyle === "simple"
  readonly property bool timerIcon: focusStyle === "alarm-clock" || focusStyle === "pomodoro"
  readonly property bool standalone: simple || timerIcon
  readonly property real burstAt: 0.32
  readonly property color mercury: "#5ad9f4"
  readonly property color tomatoRed: "#f36555"
  readonly property color tomatoLeaf: "#79b46f"
  readonly property color tomatoUnripe: "#453133"
  readonly property bool thermometerVisible: simple && lensVisible && (!finishing || finishProgress < burstAt)
  readonly property real standaloneFill: finishing ? 1
    : island.timerTotal > 0 ? Motion.unit(elapsedMs / (island.timerTotal * 1000)) : 0
  readonly property real finishDuration: Motion.finishTime(focusStyle)
  readonly property real finishProgress: finishing
    ? Motion.unit((now - island.focusFinish.at) / finishDuration) : 0
  readonly property var completion: standalone ? ({
    stretch: finishProgress < (simple ? burstAt : 1) ? 1 : 0, neck: 1, fill: 1,
    label: 1 - Motion.ease(Motion.interval(finishProgress, simple ? 0.16 : 0.60, simple ? burstAt : 1))
  }) : Motion.completion(finishProgress, Math.min(0.55, 2 * dropRadius / Math.max(1, lensDepth)))
  readonly property bool finishCheck: finishing && finishProgress >= 1
  readonly property real extension: lensVisible ? (finishing ? completion.stretch : standalone ? Motion.ease(stretch) : Motion.opening(stretch)) : 0
  readonly property bool feedEnabled: !standalone && visible && lensVisible && timerRunning && !finishing && island.animate
  readonly property real elapsedMs: timerActive
    ? Math.max(0, island.timerTotal * 1000 - island.timerRemainingAt(now)) : 0
  readonly property var feed: Motion.feedAt(island.timerTotal * 1000, elapsedMs, lensDepth)
  readonly property real displayedFill: finishing ? completion.fill : standalone ? standaloneFill : island.animate && docked ? feed.fill : fill
  onFeedEnabledChanged: Qt.callLater(refreshFeed)
  onFeedChanged: if (feed.live) shape.requestPaint()
  function refreshFeed() {
    if (!feedEnabled) { nextDrip.stop(); return }
    now = Date.now()
    armDrip()
  }
  function armDrip() {
    nextDrip.stop()
    if (!feedEnabled || feed.live || feed.wait < 0) return
    nextDrip.interval = Math.max(8, Math.ceil(feed.wait))
    nextDrip.start()
  }
  Timer {
    id: nextDrip
    onTriggered: root.refreshFeed()
  }
  readonly property real lensDepth: docked ? Math.min(Style.space(standalone ? 63 : 46), Math.max(0, height - crown - ringSize - Style.space(11))) : 0
  readonly property real dropRadius: Style.space(6.2)
  readonly property var bodyResponse: Motion.bodyResponse(feedEnabled && feed.live ? feed.impactAge : -1)
  readonly property real depthNow: lensDepth * bodyResponse.depth
  readonly property real labelOpacity: lensVisible ? (finishing ? completion.label
    : Motion.ease(Motion.interval(stretch, 0.40, 0.82))) : 0
  onExtensionChanged: shape.requestPaint()
  onRemainingSecondsChanged: {
    if (standalone) now = Date.now()
    else if (feedEnabled && !feed.live) Qt.callLater(refreshFeed)
  }
  Timer {
    interval: 65
    repeat: true
    running: root.visible && root.lensVisible && root.standalone && root.timerRunning && !root.finishing && root.island.animate
    onTriggered: root.now = Date.now()
  }
  onLensVisibleChanged: shape.requestPaint()
  onRingSizeChanged: shape.requestPaint()
  onCrownChanged: shape.requestPaint()
  property real lastFinishAt: 0
  property real lastFinishDuration: 0
  onFinishingChanged: {
    now = Date.now()
    if (finishing) { lastFinishAt = island.focusFinish.at; lastFinishDuration = finishDuration; unfold.stop() }
    else if (lastFinishAt && now - lastFinishAt >= lastFinishDuration && timerActive && visible && island.animate) {
      stretch = 0
      unfold.restart()
    }
  }
  readonly property string countdown: finishing ? "00:00"
    : IslandModel.clock(Math.ceil(Math.max(0, remainingSeconds)))
  readonly property string restingFace: {
    if (!docked && timerActive) return countdown
    if (island.activeDownloads > 0) return "↓" + Math.min(island.activeDownloads, 99)
    if (timerActive) return String(island.unread)
    const preference = island.cfg.defaultGlance
    if (preference === "unread") return String(island.unread)
    if (preference === "now-playing") return island.hasMedia ? "󰝚" : String(island.unread)
    if (preference === "focus-timer") return island.timerActive
      ? IslandModel.clock(Math.max(0, island.timerRemaining)) : String(island.unread)
    if (island.unread > 0) return String(island.unread)
    if (island.timerActive) return IslandModel.clock(Math.max(0, island.timerRemaining))
    return island.hasMedia ? "󰝚" : "0"
  }
  readonly property bool showArtwork: !timerActive && !island.activeDownloads && !island.centerCueKind
    && island.hasMedia && island.artUrl !== ""
    && (island.cfg.defaultGlance === "now-playing"
      || (island.cfg.defaultGlance === "auto" && island.unread === 0 && !island.timerActive))
  readonly property string centerFace: island.centerCueKind === "batteryCritical" || island.centerCueKind === "batteryLow"
    ? "󰀦" : island.centerCueKind === "downloadComplete" ? "󰄬"
    : island.centerCueKind === "agentWaiting" ? island.agentNote?.arg || ""
    : island.centerCueKind === "focusComplete" && (!island.animate || finishCheck) ? "󰄬"
    : restingFace

  property real stretch: 1
  // Start can happen while the expanded panel hides the ring. Consume the
  // handoff on first reveal, never on subsequent hovers or pause/resume.
  property bool pendingDrop: false
  property bool ready: false
  Component.onCompleted: {
    restore = silent ? 0 : 1
    ready = true
  }
  NumberAnimation {
    id: unfold
    target: root
    property: "stretch"
    from: 0
    to: 1
    duration: root.standalone ? Motion.simpleOpenMs : Motion.unfoldMs
    easing.type: Easing.Linear
  }
  function handoff() {
    if (!ready || !visible || !lensVisible || !pendingDrop) return
    pendingDrop = false
    now = Date.now()
    if (!island.animate || !timerRunning || finishing) {
      stretch = 1
      return
    }
    stretch = 0
    unfold.restart()
  }
  onVisibleChanged: {
    if (!visible && unfold.running) { unfold.stop(); stretch = 1 }
    else Qt.callLater(handoff)
  }
  Connections {
    target: root.island
    function onAnimateChanged() {
      if (root.island.animate) return
      unfold.stop()
      restoreColors.stop()
      root.stretch = 1
      root.restore = root.silent ? 0 : 1
    }
  }
  onTimerActiveChanged: {
    if (!ready) return
    unfold.stop()
    pendingDrop = timerActive
    stretch = timerActive ? 0 : 1
    Qt.callLater(handoff)
  }

  Accessible.role: Accessible.StaticText
  Accessible.name: timerActive ? island.tr("focus") + ", " + countdown
    : island.tr("nt_recent") + ", " + island.unread

  FrameAnimation {
    running: root.visible && ((root.finishing && root.finishProgress < 1) || (root.feedEnabled && root.feed.live))
    onTriggered: {
      root.now = Date.now()
      if (root.feedEnabled && !root.feed.live) {
        shape.requestPaint()
        root.armDrip()
      }
    }
  }

  Canvas {
    id: shape
    anchors.fill: parent
    transform: Scale { origin.y: shape.height / 2; yScale: root.inverted ? -1 : 1 }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function trace(ctx, w, lens, neck) {
      const inset = Math.max(0, root.outlineWidth / 2)
      const x = w / 2, r = Math.max(1, root.ringSize / 2 - inset)
      const y = root.ringSize / 2 + root.crown
      const t = lens ? root.extension : 0
      if (!root.docked || root.standalone) {
        ctx.arc(x, y, r, 0, Math.PI * 2)
        return
      }
      const p = Motion.lowerHalf(r, root.depthNow, t, neck * root.bodyResponse.neck, root.bodyResponse.width, root.simple)
      const shoulderX = r * Math.cos(Math.PI * 0.28)
      const shoulderY = y + r * Math.sin(Math.PI * 0.28)
      ctx.arc(x, y, r, Math.PI * 0.72, Math.PI * 2.28)
      const o = root.crown + inset
      for (let i = 0; i < p.length; i += 6)
        ctx.bezierCurveTo(x+p[i], o+p[i+1], x+p[i+2], o+p[i+3], x+p[i+4], o+p[i+5])
      for (let i = p.length - 6; i >= 0; i -= 6) {
        const endX = i ? x-p[i-2] : x-shoulderX
        const endY = i ? o+p[i-1] : shoulderY
        ctx.bezierCurveTo(x-p[i+2], o+p[i+3], x-p[i], o+p[i+1], endX, endY)
      }
    }

    onPaint: {
      const ctx = getContext("2d")
      const w = width, h = height, lens = root.lensVisible
      const cy = root.crown + root.ringSize / 2
      const p = root.finishProgress
      const neck = root.finishing ? root.completion.neck : 1
      ctx.clearRect(0, 0, w, h)
      if (root.restore < 1) {
        paintBody(ctx,w,h,lens,neck,true)
        if (root.restore > 0) {
          ctx.save()
          ctx.beginPath()
          ctx.moveTo(w/2,cy)
          ctx.arc(w/2,cy,w+h,-Math.PI/4,2*Math.PI*root.restore-Math.PI/4)
          ctx.closePath()
          ctx.clip()
          paintBody(ctx,w,h,lens,neck,false)
          ctx.restore()
        }
      } else paintBody(ctx,w,h,lens,neck,false)
      if (root.docked && root.lensVisible) {
        if (root.simple) drawThermometer(ctx, w)
        else if (root.timerIcon) drawTimerIcon(ctx, w)
      }
      if (root.docked && root.finishing && !root.standalone && !root.silent) drawFinish(ctx, w, h, p, root.island.focusFinish.style)
    }

    function tone(c, gray) {
      if (!gray) return c
      const v = c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
      return Qt.rgba(v,v,v,c.a)
    }

    function paintBody(ctx,w,h,lens,neck,gray) {
      ctx.beginPath()
      trace(ctx, w, lens, neck)
      ctx.closePath()
      const bodyColor = tone(root.surface, gray)
      const mineral = tone(root.liquid, gray)
      ctx.fillStyle = bodyColor
      ctx.fill()

      if (!root.standalone && lens && (root.displayedFill > 0 || (root.feedEnabled && root.feed.live))) {
        ctx.save()
        ctx.beginPath()
        trace(ctx, w, true, neck)
        ctx.closePath()
        ctx.clip()
        const depth = root.depthNow * root.extension
        const y = root.crown + root.ringSize + depth * (1 - root.displayedFill) - 0.75
        const wet = root.displayedFill > 0
        const ripple = root.feedEnabled && root.feed.live ? root.feed.impactAge : -1
        if (wet) {
          surfacePath(ctx, w, y, ripple)
          ctx.lineTo(w, h)
          ctx.lineTo(0, h)
          ctx.closePath()
          const tint = ctx.createLinearGradient(0, y, 0, h)
          tint.addColorStop(0, Qt.rgba(mineral.r, mineral.g, mineral.b, 0.60))
          tint.addColorStop(1, Qt.rgba(mineral.r, mineral.g, mineral.b, 0.93))
          ctx.fillStyle = tint
          ctx.fill()
          surfacePath(ctx, w, y, ripple)
          ctx.lineWidth = Style.space(0.75)
          ctx.strokeStyle = Qt.rgba(0.90, 0.97, 1, ripple >= 0 ? 0.62 * Math.exp(-ripple / 175) + 0.16 : 0.23)
          ctx.stroke()
        }
        if (root.feedEnabled && root.feed.live && (root.feed.attached || root.feed.airborne))
          drawFeedingDrop(ctx, w, mineral)
        ctx.restore()
      }

      ctx.beginPath()
      trace(ctx, w, lens, neck)
      ctx.closePath()
      ctx.lineWidth = root.outlineWidth
      ctx.strokeStyle = tone(root.outline, gray)
      ctx.stroke()


    }

    function drawTimerIcon(ctx, w) {
      const anim = Motion.iconFinish(root.focusStyle, root.finishing ? root.finishProgress : 0)
      const unit = Style.space(100) / 100
      ctx.save()
      ctx.translate(w / 2, root.crown + root.ringSize + unit * 29)
      if (root.inverted) ctx.scale(1, -1)
      ctx.scale(unit, unit)
      ctx.translate(anim.x, anim.y - 4 * (1 - root.extension))
      ctx.rotate(anim.turn)
      ctx.scale(anim.scale, anim.scale)
      ctx.globalAlpha = anim.alpha * root.extension
      if (root.focusStyle === "alarm-clock") drawAlarmClock(ctx)
      else drawTomato(ctx)
      ctx.restore()
    }

    function drawAlarmClock(ctx) {
      const ink = tone(root.liquid, root.silent)
      ctx.strokeStyle = ink
      ctx.fillStyle = tone(root.surface, root.silent)
      ctx.lineWidth = 1.8
      ctx.lineCap = "round"
      ctx.beginPath()
      ctx.moveTo(-12, -11); ctx.lineTo(-6, -16)
      ctx.moveTo(12, -11); ctx.lineTo(6, -16)
      ctx.moveTo(-7, 9); ctx.lineTo(-11, 15)
      ctx.moveTo(7, 9); ctx.lineTo(11, 15)
      ctx.stroke()
      ctx.beginPath()
      ctx.arc(0, 0, 11, 0, 2 * Math.PI)
      ctx.fill(); ctx.stroke()
      const a = 2 * Math.PI * root.standaloneFill - Math.PI / 2
      if (root.standaloneFill > 0) {
        ctx.lineWidth = 1.4
        ctx.beginPath()
        ctx.arc(0, 0, 8, -Math.PI / 2, a)
        ctx.stroke()
      }
      ctx.beginPath()
      ctx.lineWidth = 1.5
      ctx.moveTo(-3.3, -2.6)
      ctx.lineTo(0, 0)
      ctx.lineTo(5.6 * Math.cos(a), 5.6 * Math.sin(a))
      ctx.stroke()
    }

    function tomatoPath(ctx) {
      ctx.beginPath()
      ctx.moveTo(0, -7)
      ctx.bezierCurveTo(-9, -14, -16, -6, -15, 2)
      ctx.bezierCurveTo(-14, 15, 14, 15, 15, 2)
      ctx.bezierCurveTo(16, -6, 9, -14, 0, -7)
      ctx.closePath()
    }

    function drawTomato(ctx) {
      ctx.fillStyle = tone(root.tomatoUnripe, root.silent)
      tomatoPath(ctx)
      ctx.fill()
      ctx.save()
      ctx.clip()
      ctx.fillStyle = tone(root.tomatoRed, root.silent)
      const top = 13 - 25 * root.standaloneFill
      ctx.fillRect(-16, top, 32, 13 - top)
      ctx.restore()
      ctx.strokeStyle = tone(root.tomatoRed, root.silent)
      ctx.lineWidth = 1.2
      tomatoPath(ctx)
      ctx.stroke()
      ctx.fillStyle = tone(root.tomatoLeaf, root.silent)
      ctx.beginPath()
      ctx.moveTo(0, -14); ctx.lineTo(1.5, -10); ctx.lineTo(8, -10)
      ctx.lineTo(4, -6); ctx.lineTo(0, -8); ctx.lineTo(-4, -6)
      ctx.lineTo(-8, -10); ctx.lineTo(-1.5, -10)
      ctx.closePath(); ctx.fill()
    }

    function thermometerPath(ctx, tube, bulb) {
      const b = 38
      const neck = b - Math.sqrt(bulb * bulb - tube * tube)
      ctx.beginPath()
      ctx.moveTo(-tube, neck)
      ctx.lineTo(-tube, 5)
      ctx.arc(0, 5, tube, Math.PI, 2 * Math.PI)
      ctx.lineTo(tube, neck)
      const join = Math.acos(tube / bulb)
      ctx.arc(0, b, bulb, -join, Math.PI + join)
      ctx.closePath()
    }

    function drawThermometer(ctx, w) {
      const p = root.finishProgress
      const hot = tone(Qt.rgba(1, 0.30, 0.33, 1), root.silent)
      const unit = Style.space(100) / 100
      ctx.save()
      ctx.translate(w / 2, root.crown + root.ringSize + unit * (root.inverted ? 53 : 6))
      ctx.scale(unit, root.inverted ? -unit : unit)
      if (root.thermometerVisible && root.extension > 0) {
        ctx.translate(0, -4 * (1 - root.extension))
        ctx.globalAlpha = root.extension
        thermometerPath(ctx, 4.6, 9)
        ctx.fillStyle = tone(root.surface, root.silent)
        ctx.fill()
        ctx.save()
        thermometerPath(ctx, 2.9, 7.3)
        ctx.clip()
        const y = 31 - 29 * root.standaloneFill
        ctx.fillStyle = root.finishing ? hot : tone(root.mercury, root.silent)
        ctx.fillRect(-10, y, 20, 49 - y)
        ctx.restore()
        thermometerPath(ctx, 4.6, 9)
        ctx.lineWidth = 1.15
        ctx.strokeStyle = root.finishing ? hot : tone(root.countColor, root.silent)
        ctx.stroke()
        ctx.globalAlpha = 0.42 * root.extension
        ctx.beginPath()
        for (let i = 0; i < 5; i++) {
          const mark = 7 + i * 5
          const end = i % 2 === 0 ? 12 : 10
          ctx.moveTo(8, mark); ctx.lineTo(end, mark)
          ctx.moveTo(-8, mark); ctx.lineTo(-end, mark)
        }
        ctx.lineWidth = 0.8
        ctx.stroke()
      } else if (root.finishing && p >= root.burstAt && p < 1) {
        // The fragments begin at the bulb, not at a separate overlay origin.
        const t = Motion.interval(p, root.burstAt, 1)
        ctx.fillStyle = hot
        for (let i = 0; i < 8; i++) {
          const a = i * Math.PI / 4 + 0.22
          const r = 4 + (i % 2 === 0 ? 22 : 16) * t
          const x = r * Math.cos(a)
          const y = 36 + 0.70 * r * Math.sin(a) + 9 * t * t
          ctx.globalAlpha = (1 - t) * (1 - t)
          ctx.beginPath()
          ctx.arc(x, y, (i % 2 === 0 ? 2.2 : 1.6) * (1 - 0.48 * t), 0, 2 * Math.PI)
          ctx.fill()
        }
      }
      ctx.restore()
    }

    function surfacePath(ctx, w, y, age) {
      const half = Math.max(1, root.ringSize * 0.36)
      ctx.beginPath()
      for (let i = 0; i <= 30; i++) {
        const x = w * i / 30
        const q = (x - w / 2) / half
        const v = y + Style.space(1.6) * (1 - Math.min(1, q * q))
          + Motion.rippleAt(q, age, Style.space(1))
        if (i === 0) ctx.moveTo(x, v)
        else ctx.lineTo(x, v)
      }
    }

    function drawFeedingDrop(ctx, w, tint) {
      const x = w / 2
      const mouth = root.crown + root.ringSize - Style.space(2)
      const r = Style.space(3.25)
      const sample = root.feed
      const attached = sample.attached
      const radius = attached ? r * (0.5 + 0.5 * sample.birth) : r
      const cy = mouth + Style.space(8) * sample.birth + sample.fall
      const top = cy - radius, bottom = cy + radius * 1.13
      const shoulder = radius * 0.43
      const shoulderY = top + radius * 0.24
      const throat = Math.max(0.15, radius * 0.82 * sample.neck)
      ctx.beginPath()
      if (attached) {
        ctx.moveTo(x - Style.space(2), mouth)
        ctx.bezierCurveTo(x - throat, mouth + (shoulderY - mouth) * 0.65,
          x - throat, shoulderY - radius * 0.42, x - shoulder, shoulderY)
      } else ctx.moveTo(x - shoulder, shoulderY)
      ctx.bezierCurveTo(x - radius * 0.76, shoulderY + radius * 0.15, x - radius, cy - radius * 0.23, x - radius, cy)
      ctx.bezierCurveTo(x - radius, cy + radius * 0.74, x - radius * 0.54, bottom, x, bottom)
      ctx.bezierCurveTo(x + radius * 0.54, bottom, x + radius, cy + radius * 0.74, x + radius, cy)
      ctx.bezierCurveTo(x + radius, cy - radius * 0.23, x + radius * 0.76, shoulderY + radius * 0.15, x + shoulder, shoulderY)
      if (attached)
        ctx.bezierCurveTo(x + throat, shoulderY - radius * 0.42, x + throat,
          mouth + (shoulderY - mouth) * 0.65, x + Style.space(2), mouth)
      else
        ctx.quadraticCurveTo(x, top - radius * 0.31, x - shoulder, shoulderY)
      ctx.closePath()
      const glint = ctx.createRadialGradient(x-radius*0.32, cy-radius*0.42, 0, x, cy, radius*1.5)
      glint.addColorStop(0, Qt.rgba(0.87, 0.96, 1, 0.92))
      glint.addColorStop(0.36, Qt.rgba(tint.r, tint.g, tint.b, 0.86))
      glint.addColorStop(1, Qt.rgba(tint.r * 0.72, tint.g * 0.77, tint.b * 0.87, 0.85))
      ctx.fillStyle = glint
      ctx.fill()
    }

    function drawFinish(ctx, w, h, p, style) {
      if (p < Motion.release || p >= 1) return
      const x = w / 2
      const r = root.dropRadius
      const impact = h - Style.space(3)
      const initialY = root.crown + root.ringSize + root.lensDepth - 1.22 * r
      const gap = Math.max(1, impact - initialY - r)
      const bubble = style === "bubble-pop"
      const drop = Motion.detached((p - Motion.release) * Motion.finishMs / 1000, r, gap, bubble)
      const rx = drop.rx * drop.pop, ry = drop.ry * drop.pop
      if (drop.alpha <= 0.001) return
      const cy = drop.airborne ? initialY + drop.travel : impact - ry - drop.bounce
      if (!bubble && !drop.airborne) {
        drawSplash(ctx, x, impact, drop)
        return
      }
      ctx.globalAlpha = drop.alpha
      ctx.beginPath()
      ctx.moveTo(x, cy - ry)
      ctx.bezierCurveTo(x + rx * (bubble ? 0.56 : 0.35), cy - ry,
        x + rx, cy - ry * 0.30, x + rx, cy)
      ctx.bezierCurveTo(x + rx, cy + ry * 0.70, x + rx * 0.55, cy + ry, x, cy + ry)
      ctx.bezierCurveTo(x - rx * 0.55, cy + ry, x - rx, cy + ry * 0.70, x - rx, cy)
      ctx.bezierCurveTo(x - rx, cy - ry * 0.30,
        x - rx * (bubble ? 0.56 : 0.35), cy - ry, x, cy - ry)
      const reflection = ctx.createRadialGradient(x-rx*0.3, cy-ry*0.4, 0, x, cy, Math.max(rx, ry))
      const tint = root.liquid
      reflection.addColorStop(0, Qt.rgba(Motion.mix(tint.r, 1, 0.28), Motion.mix(tint.g, 1, 0.28),
        Motion.mix(tint.b, 1, 0.28), 0.91))
      reflection.addColorStop(1, tint)
      ctx.fillStyle = reflection
      ctx.fill()
      ctx.globalAlpha = 1
    }

    function drawSplash(ctx, x, ground, drop) {
      const s = Motion.splashAt(drop.impactAge)
      const radius = root.dropRadius
      const span = Math.min(width / 2 - 1, drop.rx * s.spread)
      const height = Math.max(2, 2 * drop.ry * (1 - 0.47 * s.rim))
      const lip = radius * s.rim
      const color = root.liquid
      ctx.globalAlpha = drop.alpha
      ctx.beginPath()
      const top = ground - height
      const mid = ground - height / 2
      ctx.moveTo(x - span, mid)
      ctx.bezierCurveTo(x - span, mid - height * 0.28 - lip,
        x - span * 0.58, top - lip, x, top + lip * 0.24)
      ctx.bezierCurveTo(x + span * 0.58, top - lip, x + span, mid - height * 0.28 - lip, x + span, mid)
      ctx.bezierCurveTo(x + span, mid + height * 0.28, x + span * 0.55, ground, x, ground)
      ctx.bezierCurveTo(x - span * 0.55, ground, x - span, mid + height * 0.28, x - span, mid)
      const tint = ctx.createLinearGradient(0, ground-height-lip, 0, ground)
      tint.addColorStop(0, Qt.rgba(Motion.mix(color.r, 1, 0.4), Motion.mix(color.g, 1, 0.4), Motion.mix(color.b, 1, 0.4), 1))
      tint.addColorStop(1, color)
      ctx.fillStyle = tint
      ctx.fill()
      if (s.beadAlpha > 0.02) {
        const ox = Math.min(width / 2 - 3, radius * s.beadX)
        const y = ground - height - radius * s.beadLift
        ctx.globalAlpha = drop.alpha * s.beadAlpha
        ctx.fillStyle = color
        for (const side of [-1, 1]) {
          ctx.beginPath()
          ctx.arc(x + side * ox, y + (side === 1 ? 1.35 : 0), Math.max(0.6, radius * (side === 1 ? 0.20 : 0.26)), 0, Math.PI * 2)
          ctx.fill()
        }
      }
      ctx.globalAlpha = 1
    }
  }

  Connections {
    target: root
    function onFillChanged() { shape.requestPaint() }
    function onSurfaceChanged() { shape.requestPaint() }
    function onOutlineChanged() { shape.requestPaint() }
    function onOutlineWidthChanged() { shape.requestPaint() }
    function onLiquidChanged() { shape.requestPaint() }
    function onFinishProgressChanged() { shape.requestPaint() }
    function onDisplayedFillChanged() { shape.requestPaint() }
    function onFinishingChanged() { shape.requestPaint() }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.max(0, (root.island.timerActive ? Style.space(52) : parent.height) / 2 - height / 2)
    width: parent.width - Style.space(16)
    horizontalAlignment: Text.AlignHCenter
    elide: Text.ElideRight
    text: root.centerFace
    color: root.island.centerCueKind === "batteryCritical" ? Commons.Color.urgent
      : root.island.centerCueKind === "batteryLow" || root.island.centerCueKind === "agentWaiting" ? Commons.Color.warning
      : root.island.centerCueKind === "downloadComplete" || root.finishCheck ? Commons.Color.pick("island.success", "#48b97e")
      : root.countColor
    style: Text.Outline
    styleColor: root.surface
    font.family: Style.font.family
    font.pixelSize: root.island.centerCueKind === "agentWaiting" ? Style.font.caption : Style.font.heading
    font.bold: true
    visible: !root.docked && text !== "" && !(root.showArtwork && cover.status === Image.Ready)
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity {
      enabled: root.island.animate
      NumberAnimation { duration: Style.duration(170); easing.type: Easing.OutCubic }
    }
  }

  Text {
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.rightMargin: Style.space(6)
    text: "☾"
    color: root.countColor
    opacity: root.docked ? 0 : 1 - root.restore
    font.pixelSize: Style.font.heading
  }

  Image {
    id: cover
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.max(0, (root.island.timerActive ? Style.space(52) : parent.height) / 2 - height / 2)
    width: Style.space(36)
    height: width
    source: root.visible && !root.docked && root.showArtwork ? root.island.artUrl : ""
    sourceSize: Qt.size(72, 72)
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    visible: !root.docked && root.showArtwork && status === Image.Ready
  }

  Text {
    id: timeLabel
    anchors.horizontalCenter: parent.horizontalCenter
    readonly property real centerDepth: root.crown + root.ringSize + (root.standalone ? Style.space(62) : root.depthNow * root.extension - Style.space(15))
    y: (root.inverted ? parent.height - centerDepth : centerDepth) - height / 2
    width: Math.min(parent.width - Style.space(10), Style.space(46))
    horizontalAlignment: Text.AlignHCenter
    fontSizeMode: Text.HorizontalFit
    minimumPixelSize: Style.space(9)
    text: root.countdown
    color: root.countColor
    style: Text.Outline
    styleColor: root.surface
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
    font.features: { "tnum": 1 }
    visible: root.lensVisible
    opacity: root.labelOpacity
  }

  AgentHat {
    visible: !root.docked && root.island.cfg.agentDot && root.island.agentsWaiting
    x: parent.width / 2 - root.ringSize * 0.50
    y: 0
    agent: root.island.waitingAgents?.[0]?.agent ?? ""
    styleChoice: root.island.cfg.agentHatStyle ?? "agent"
    label: visible ? root.island.tr("agentWaiting", displayName) : ""
    muted: root.silent
  }
}
