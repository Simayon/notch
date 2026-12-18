import QtQuick
import qs.Commons
import qs.Commons as Commons
import "IslandModel.js" as IslandModel

// Floating closed state: a compact status ring that pulls its own lower
// contour into the focus timer lens. The canvas is display-only and adds no
// pointer region; the existing bar hit zones remain in control.
Item {
  id: root

  required property var island
  property color surface: Commons.Color.bar.background
  property color outline: Commons.Color.bar.text
  property real outlineWidth: 1
  property color liquid: Commons.Color.accent
  property color countColor: Commons.Color.bar.text
  readonly property bool silent: island.doNotDisturb
  property real restore: silent ? 0 : 1
  Behavior on restore {
    enabled: root.island.animate && !root.silent
    NumberAnimation { duration: 400 }
  }
  onRestoreChanged: shape.requestPaint()
  property real now: Date.now()
  property bool digitsRevealed: false

  readonly property bool timerActive: island.timerActive
  readonly property bool timerRunning: island.timerRunning
  readonly property real remainingSeconds: timerActive && timerRunning && island.animate
    ? island.timerRemainingAt(now) / 1000 : island.timerRemaining
  readonly property real fill: timerActive && island.timerTotal > 0
    ? Math.max(0, Math.min(1, 1 - remainingSeconds / island.timerTotal)) : 0
  readonly property bool finishing: !!island.focusFinish && island.centerCueKind === "focusComplete"
  readonly property real finishProgress: finishing
    ? Math.max(0, Math.min(1, (now - island.focusFinish.at) / 1700)) : 0
  readonly property real displayedFill: {
    if (!finishing) return fill
    const p = finishProgress
    if (p < 0.18) return 1
    if (p < 0.45) {
      const t = (p - 0.18) / 0.27
      const eased = t * t * (3 - 2 * t)
      return 1 - 0.65 * eased
    }
    if (p < 0.78) return 0.35
    const t = Math.max(0, Math.min(1, (p - 0.78) / 0.22))
    return 0.35 * (1 - t * t * (3 - 2 * t))
  }
  readonly property string countdown: finishing ? "00:00"
    : IslandModel.clock(Math.ceil(Math.max(0, remainingSeconds)))
  readonly property string restingFace: {
    const preference = island.cfg.defaultGlance
    if (preference === "unread") return String(island.unread)
    if (preference === "now-playing") return island.hasMedia ? "󰝚" : String(island.unread)
    if (preference === "focus-timer") return island.timerActive
      ? IslandModel.clock(Math.max(0, island.timerRemaining)) : String(island.unread)
    if (island.unread > 0) return String(island.unread)
    if (island.timerActive) return IslandModel.clock(Math.max(0, island.timerRemaining))
    return island.hasMedia ? "󰝚" : "0"
  }
  readonly property bool showArtwork: !island.centerCueKind
    && island.hasMedia && island.artUrl !== ""
    && (island.cfg.defaultGlance === "now-playing"
      || (island.cfg.defaultGlance === "auto" && island.unread === 0 && !island.timerActive))
  readonly property string centerFace: island.centerCueKind === "batteryCritical" || island.centerCueKind === "batteryLow"
    ? "󰀦" : island.centerCueKind === "downloadComplete" ? "󰄬"
    : island.centerCueKind === "agentWaiting" ? island.agentNote?.arg || ""
    : island.centerCueKind === "focusComplete" && !island.animate ? "󰄬"
    : restingFace

  function revealDigitsWhenSettled() {
    if (!visible || !timerActive || digitsRevealed) return
    if (!island.animate) { digitsRevealed = true; return }
    if (island.timerTotal - remainingSeconds >= 0.45) digitsRevealed = true
    else digitsDelay.restart()
  }
  onVisibleChanged: revealDigitsWhenSettled()
  onTimerActiveChanged: {
    if (!timerActive) { digitsRevealed = false; digitsDelay.stop() }
    else revealDigitsWhenSettled()
  }
  onTimerRunningChanged: revealDigitsWhenSettled()

  Accessible.role: Accessible.StaticText
  Accessible.name: timerActive ? island.tr("focus") + ", " + countdown
    : island.tr("nt_recent") + ", " + island.unread

  FrameAnimation {
    running: root.visible && root.island.animate
      && ((root.timerActive && root.timerRunning) || root.finishing)
    onTriggered: root.now = Date.now()
  }
  Timer {
    id: digitsDelay
    interval: 390
    onTriggered: root.digitsRevealed = true
  }

  Canvas {
    id: shape
    anchors.fill: parent
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function trace(ctx, w, h, lens, neckScale) {
      if (!lens) {
        ctx.arc(w / 2, h / 2, Math.min(w, h) * 0.43, 0, Math.PI * 2)
        return
      }
      const sx = w / 82, sy = h / 106
      const nr = 41 + 12 * neckScale
      const nrc = 41 + 8 * neckScale
      const nlc = 41 - 8 * neckScale
      const nl = 41 - 12 * neckScale
      ctx.moveTo(41 * sx, 1 * sy)
      ctx.bezierCurveTo(55 * sx, 1 * sy, 68 * sx, 13 * sy, 68 * sx, 27 * sy)
      ctx.bezierCurveTo(68 * sx, 39 * sy, (41 + 16 * neckScale) * sx, 43 * sy, nr * sx, 50 * sy)
      ctx.bezierCurveTo((41 + 7 * neckScale) * sx, 56 * sy, nrc * sx, 61 * sy, 59 * sx, 67 * sy)
      ctx.bezierCurveTo(72 * sx, 77 * sy, 70 * sx, 98 * sy, 41 * sx, 105 * sy)
      ctx.bezierCurveTo(12 * sx, 98 * sy, 10 * sx, 77 * sy, 23 * sx, 67 * sy)
      ctx.bezierCurveTo(nlc * sx, 61 * sy, (41 - 7 * neckScale) * sx, 56 * sy, nl * sx, 50 * sy)
      ctx.bezierCurveTo((41 - 16 * neckScale) * sx, 43 * sy, 14 * sx, 39 * sy, 14 * sx, 27 * sy)
      ctx.bezierCurveTo(14 * sx, 13 * sy, 27 * sx, 1 * sy, 41 * sx, 1 * sy)
    }

    onPaint: {
      const ctx = getContext("2d")
      const w = width, h = height, lens = root.timerActive
      const p = root.finishProgress
      const neck = !root.finishing ? 1 : p < 0.18 ? 1 - 0.72 * (p / 0.18)
        : p < 0.72 ? 0.28 : 0.28 + 0.72 * Math.min(1, (p - 0.72) / 0.28)
      ctx.clearRect(0, 0, w, h)
      if (root.restore < 1) {
        paintBody(ctx,w,h,lens,neck,true)
        if (root.restore <= 0) return
        ctx.save()
        ctx.beginPath()
        ctx.moveTo(w/2,h/2)
        ctx.arc(w/2,h/2,w+h,-Math.PI/4,2*Math.PI*root.restore-Math.PI/4)
        ctx.closePath()
        ctx.clip()
        paintBody(ctx,w,h,lens,neck,false)
        ctx.restore()
      } else paintBody(ctx,w,h,lens,neck,false)
      if (root.finishing) drawFinish(ctx, w, h, p, root.island.focusFinish.style)
    }

    function tone(c, gray) {
      if (!gray) return c
      const v = c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
      return Qt.rgba(v,v,v,c.a)
    }

    function paintBody(ctx,w,h,lens,neck,gray) {
      ctx.beginPath()
      trace(ctx, w, h, lens, neck)
      ctx.closePath()
      ctx.fillStyle = tone(root.surface, gray)
      ctx.fill()

      if (lens && root.displayedFill > 0) {
        ctx.save()
        ctx.beginPath()
        trace(ctx, w, h, true, neck)
        ctx.closePath()
        ctx.clip()
        const y = h * (1 - root.displayedFill)
        ctx.beginPath()
        ctx.moveTo(0, y)
        ctx.quadraticCurveTo(w / 2, y - Math.min(2, h * 0.02), w, y)
        ctx.lineTo(w, h)
        ctx.lineTo(0, h)
        ctx.closePath()
        ctx.fillStyle = tone(root.liquid, gray)
        ctx.fill()
        ctx.restore()
      }

      ctx.beginPath()
      trace(ctx, w, h, lens, neck)
      ctx.closePath()
      ctx.lineWidth = root.outlineWidth
      ctx.strokeStyle = tone(root.outline, gray)
      ctx.stroke()
    }

    function drawFinish(ctx, w, h, progress, style) {
      if (style === "bubble-pop") {
        const rise = Math.max(0, Math.min(1, (progress - 0.18) / 0.3))
        if (progress < 0.84) {
          const x = w / 2
          const y = h * (0.55 - 0.22 * rise + (progress > 0.5 && progress < 0.66 ? 0.015 : 0))
          const radius = h * (0.035 + 0.035 * rise)
          const squash = progress > 0.5 && progress < 0.66 ? 0.72 : 1
          ctx.beginPath()
          ctx.ellipse(x - radius / squash, y - radius * squash, 2 * radius / squash, 2 * radius * squash)
          ctx.fillStyle = root.liquid
          ctx.fill()
          ctx.lineWidth = Math.max(1, root.outlineWidth)
          ctx.strokeStyle = root.outline
          ctx.stroke()
        } else if (progress < 0.96) {
          const t = Math.max(0, Math.min(1, (progress - 0.84) / 0.12))
          const radius = h * 0.07 * (1 - t)
          ctx.beginPath()
          ctx.arc(w / 2, h * 0.33, radius, 0, Math.PI * 2)
          ctx.strokeStyle = root.outline
          ctx.lineWidth = Math.max(1, root.outlineWidth)
          ctx.stroke()
        }
        return
      }

      if (progress >= 0.18 && progress < 0.7) {
        const t = Math.max(0, Math.min(1, (progress - 0.18) / 0.52))
        const y = h * (0.51 + 0.3 * t)
        const r = h * (0.035 + 0.012 * Math.sin(t * Math.PI))
        ctx.beginPath()
        ctx.moveTo(w / 2, y - r * 1.35)
        ctx.bezierCurveTo(w / 2 + r, y - r * 0.55, w / 2 + r, y + r * 0.7, w / 2, y + r)
        ctx.bezierCurveTo(w / 2 - r, y + r * 0.7, w / 2 - r, y - r * 0.55, w / 2, y - r * 1.35)
        ctx.closePath()
        ctx.fillStyle = root.liquid
        ctx.fill()
      } else if (progress >= 0.7 && progress < 0.92) {
        const t = (progress - 0.7) / 0.22
        ctx.globalAlpha = 1 - t
        ctx.beginPath()
        const rx = w * (0.27 - 0.08 * t), ry = h * (0.035 + 0.008 * t)
        ctx.ellipse(w / 2 - rx, h * 0.83 - ry, 2 * rx, 2 * ry)
        ctx.fillStyle = root.liquid
        ctx.fill()
        const bead = h * 0.025 * (1 - t)
        ctx.beginPath(); ctx.arc(w * 0.31, h * 0.79, bead, 0, Math.PI * 2); ctx.fill()
        ctx.beginPath(); ctx.arc(w * 0.69, h * 0.79, bead * 0.8, 0, Math.PI * 2); ctx.fill()
        ctx.globalAlpha = 1
      }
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
      : root.island.centerCueKind === "downloadComplete" ? Commons.Color.pick("island.success", Commons.Color.accent)
      : root.countColor
    style: Text.Outline
    styleColor: root.surface
    font.family: Style.font.family
    font.pixelSize: root.island.centerCueKind === "agentWaiting" ? Style.font.caption : Style.font.heading
    font.bold: true
    visible: text !== "" && !(root.showArtwork && cover.status === Image.Ready)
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
    opacity: 1 - root.restore
    font.pixelSize: Style.font.heading
  }

  Image {
    id: cover
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.max(0, (root.island.timerActive ? Style.space(52) : parent.height) / 2 - height / 2)
    width: Style.space(36)
    height: width
    source: root.showArtwork ? root.island.artUrl : ""
    sourceSize: Qt.size(72, 72)
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    visible: root.showArtwork && status === Image.Ready
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height * 0.70
    text: root.countdown
    color: root.countColor
    style: Text.Outline
    styleColor: root.surface
    font.family: Style.font.family
    font.pixelSize: Style.font.heading
    font.bold: true
    font.features: { "tnum": 1 }
    visible: root.timerActive
    opacity: root.digitsRevealed ? 1 : 0
    Behavior on opacity {
      enabled: root.island.animate
      NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic }
    }
  }

  Text {
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.rightMargin: Style.space(5)
    anchors.topMargin: Style.space(30)
    text: root.island.activeDownloads > 0 ? "󰇚 " + root.island.activeDownloads : ""
    color: root.liquid
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.bold: true
    visible: text !== ""
    Accessible.name: root.island.activeDownloads + " active downloads"
  }
}
