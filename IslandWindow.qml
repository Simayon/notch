import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "IslandGeometry.js" as IslandGeometry
import "AgentModel.js" as AgentModel
import "IslandIdle.js" as IslandIdle
import "MediaModel.js" as MediaModel

// One strip per screen along the bar's edge, just deep enough for the open
// island. The surface itself is transparent and its input region is only a
// few hot zones while closed, so it never steals clicks from the bar or from
// windows.
//
// Everything is laid out in "along" (with the bar) and "across" (depth from
// the screen edge) terms, so a bar at the bottom or on a side gets the same
// island hanging from it, pointing into the screen.
PanelWindow {
  id: win

  required property var island

  function focusLayout() {
    return { screen: screenName, mode: mode, configuredCorner: configuredCorner,
      theme: { mode: theme.mode, panel: String(theme.panel), panelAlpha: theme.panel.a, pillAlpha: theme.pill.a, rim: theme.rim, frosted: theme.frostedBackdrop, refractive: theme.refractiveBackdrop, ink: String(theme.ink),
        faceInk: String(glance.palette.windowText), menuInk: String(statusLoader.item?.ink ?? "") },
      cornerPosition: island.cfg.cornerPosition, cornerBottom: cornerBottom,
      effectiveCorner: selectedCorner, dropletStyle: glance.look,
      triangularMask: lyricPill.triangularMask, list: !!statusLoader.item?.vertical,
      menuLayout: island.cfg.cornerExpand, expansion: lyricPill.expand,
      volumeOpen: cornerVolumeOpen, volumeMorph: lyricPill.volumeMix,
      volumeBounds: volumeControls.item?.sliderRect() ?? null,
      menuBounds: {x: lyricPill.x + statusLoader.x, y: lyricPill.y + statusLoader.y,
        width: statusLoader.width, height: statusLoader.height},
      faceOpacity: glance.visible ? glance.opacity : 0, menuOpacity: statusLoader.visible ? statusLoader.opacity : 0,
      stripMetrics: { cell: statusLoader.item?.cell ?? 0, gap: statusLoader.item?.iconGap ?? 0,
        icon: statusLoader.item?.iconSize ?? 0, wifiInk: statusLoader.item?.wifiInk.tightBoundingRect ?? null, gridWidth: statusLoader.implicitWidth, gridHeight: statusLoader.implicitHeight,
        inwardGrowth: lyricPill.inwardGrowth, fullWidth: lyricPill.fullW, fullHeight: lyricPill.fullH },
      viewport: {width: width, height: height},
      cornerBounds: {x: lyricPill.x, y: lyricPill.y, width: lyricPill.width, height: lyricPill.height},
      bodyAnchor: lyricsBody ? "lyrics" : cornerBody ? "corner" : "clock",
      cornerReturning: cornerReturning, clockNotchVisible: notchShown,
      clockBounds: {x: clockZone.x, y: clockZone.y, width: clockZone.width, height: clockZone.height},
      cornerSurfacePainted: lyricPill.visible && lyricPill.opacity > 0,
      renderedPage: openView && openView.visible ? openView.page : "",
      lyricsExpanded: lyricsExpanded, lyricsPlayer: lyricsPlayerVisible,
      lyricsStacked: stackedLyrics, lyricsRail: lyricsRail,
      lyricsPushActive: lyricsPushActive, lyricsPushY: lyricsPushY,
      lyricsStackPreview: stackedLyrics ? lyricsBox(Style.space(246), Math.min(Style.space(150), lyricsRail)) : null,
      panelBounds: {x: body.x, y: body.y, width: body.width, height: body.height},
      hitBounds: {x: islandZone.x, y: islandZone.y, width: islandZone.width, height: islandZone.height},
      lensBounds: {x: dockLens.x, y: dockLens.y, width: dockLens.width, height: dockLens.height, inverted: dockLens.inverted},
      clockFace: clockFace.visible, clockMorph: clockFace.lensVisible,
      agentHat: island.agentsWaiting && island.cfg.agentDot
        ? AgentModel.hatKind(island.waitingAgents[0].agent, island.cfg.agentHatStyle) : null,
      levitatingHat: cornerHat.visible ? {x: cornerHat.x, y: cornerHat.y, size: cornerHat.size,
        shift: cornerHatShift, spinning: cornerHat.spinning} : null,
      agentWaitingChip: waitingChip.visible ? { text: waitingChip.label, x: waitingChip.x, y: waitingChip.y,
        width: waitingChip.width, height: waitingChip.height, canJump: waitingChip.canJump } : null,
      downloadPopout: downloadLabel.visible, usbCapacityLabel: usbLabel.visible ? usbLabel.text : "",
      usbCapacityBounds: {x: usbLabel.x, y: usbLabel.y, width: usbLabel.width, height: usbLabel.height}, dndRingRestore: glance.rings ? glance.restore : -1, cornerFace: glance.visible, ringsCenterFace: glance.rings ? glance.ringsCenterFace : "",
      cornerLens: dockLens.visible && dockLens.lensVisible,
      faucetDrop: dockLens.visible && dockLens.lensVisible && !dockLens.standalone,
      thermometer: dockLens.visible && dockLens.thermometerVisible,
      thermometerHot: dockLens.visible && dockLens.simple && dockLens.finishing && dockLens.thermometerVisible,
      oneContour: dockLens.visible && !dockLens.standalone,
      extension: dockLens.extension, focusStyle: dockLens.focusStyle, dripActive: dockLens.feedEnabled && dockLens.feed.live,
      dripImpact: dockLens.feedEnabled && dockLens.feed.live && dockLens.feed.impactAge >= 0,
      fill: dockLens.visible ? dockLens.displayedFill : 0,
      bodyDepth: dockLens.visible ? dockLens.depthNow : 0, idleGauges: glance.visible && glance.rings && !dockLens.lensVisible,
      cornerX: dockLens.x, cornerY: dockLens.y, ringX: lyricPill.x, ringY: lyricPill.y }
  }

  readonly property string edge: island.barPosition
  readonly property bool vertical: IslandGeometry.isVertical(edge)
  readonly property string screenName: screen ? String(screen.name || "") : ""
  readonly property int barSize: island.barHidden ? 0
    : island.barSizeFor(screenName, vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal)
  readonly property int pad: Style.spacing.xxxl
  // An island needs soft corners to read as one; sharp themes still get
  // their square bar, the island just rounds off below it.
  readonly property int radius: Math.max(Style.cornerRadius, Style.space(18))
  readonly property int ear: Style.space(10)

  NotchSurface {
    id: theme
    mode: win.island.cfg.statusSurface
    systemGlassy: win.island.glassy
    systemBase: Commons.Color.bar.background
    systemInk: Commons.Color.bar.text
    glassTransparency: win.island.cfg.glassTransparency ?? 42
    liquidTransparency: win.island.cfg.liquidTransparency ?? 100
    liquidRim: win.island.cfg.liquidRim ?? 65
    liquidPanelTint: win.island.cfg.liquidPanelTint ?? 100
    liquidLegibility: win.island.cfg.liquidLegibility !== false
    refractiveBackdrop: liquid && win.island.refractionActive
    frostedBackdrop: liquid && win.island.wantsBlur && !refractiveBackdrop
  }
  // One palette follows the visual tree of the layer window, including loaders
  // reparented between the bar and the floating corner pill.
  Binding { target: win.contentItem.palette; property: "windowText"; value: theme.ink }
  Binding { target: win.contentItem.palette; property: "window"; value: theme.base }
  readonly property color surface: compact ? theme.pill : theme.panel
  readonly property color shellStroke: Commons.Color.composed("island.border", "island.border-alpha",
    theme.liquid ? "white" : theme.ink, theme.liquid ? theme.rimReflection * 0.19 : theme.base.hslLightness > 0.5 ? 0.16 : 0.08)
  readonly property real shellStrokeWidth: Number(Commons.Color.pick("island.border-width", "1"))
  readonly property int openWidth: MediaModel.fitWidth(island.openWidth,
    screen ? screen.width - (vertical ? barSize : 0) : 1920, Style.space(100) / 100,
    ear + Style.space(8))
  // How far into the screen the window reaches; the open island is capped
  // to it.
  readonly property int maxDepth: vertical ? openWidth + Style.space(24)
    : Math.max(Style.space(300), Math.min(Style.space(640), (screen ? screen.height : 1080) - barSize - Style.space(60)))
  readonly property real screenLength: vertical ? height : width

  // Hot zones: throwing the pointer at the screen edge over the clock (the
  // notch gesture), resting it on the clock, or just past the bar.
  readonly property bool hotZones: island.hoverOpen && !island.barHidden && !inFullscreen
  readonly property int edgeThickness: 2
  readonly property int stripDepth: Math.max(Style.space(8), notchDepth + Style.space(2))
  readonly property int stripLength: Style.space(320)
  readonly property bool configuredCorner: island.cfg.cornerMode && island.cfg.statusStrip
  // A fixed screen corner may be opposite the bar. Give it the full screen
  // as a coordinate space; the input mask still covers only real controls.
  readonly property bool triangleCorner: configuredCorner && island.cfg.cornerDroplet && island.cfg.cornerStyle === "triangle"
  // Reserve a stable edge rail in the stacked setting even while no lyric is
  // showing; the widget must not jump each time a line appears.
  readonly property bool cornerLyricsEnabled: configuredCorner && island.cfg.lyricsPeek && island.lyricsEnabled
  readonly property bool stackedLyrics: cornerLyricsEnabled && island.cfg.cornerLyrics === "above"
  readonly property bool pushLyrics: cornerLyricsEnabled && island.cfg.cornerLyrics === "lyrics-top"
  readonly property bool fixedCorner: configuredCorner && (triangleCorner || stackedLyrics || pushLyrics
    || island.cfg.cornerPosition !== "auto")
  readonly property string selectedCorner: island.cfg.cornerPosition === "auto"
    ? (edge === "bottom" ? "bottom-right" : "top-right") : island.cfg.cornerPosition
  readonly property bool cornerBottom: fixedCorner ? selectedCorner.startsWith("bottom-") : edge === "bottom"
  readonly property bool cornerLeft: fixedCorner && selectedCorner.endsWith("-left")
  // Fixed placement is for the corner widget, not the main clock panel.
  readonly property bool cornerBody: !lyricsBody && (cornerReturning
    || IslandGeometry.panelAtCorner(corner, fixedCorner, mode, island.openAnchor))
  // A queued lyric glance must not steal the panel's origin mid-collapse.
  readonly property bool cornerReturning: corner && !expanded && morph
    && cornerPanelSeed !== null && body.width > 0.5 && body.height > 0.5
  readonly property bool bodyVertical: vertical && !cornerBody && !lyricsBody
  readonly property bool bodyBottom: lyricsBody && corner ? (!pushLyrics && (stackedLyrics ? !cornerBottom : cornerBottom))
    : cornerBody ? cornerBottom : edge === "bottom"
  property var cornerPanelSeed: null
  function cornerPanelBox(w, h) {
    return cornerPanelSeed
      ? IslandGeometry.cornerPanelBox(cornerPanelSeed, cornerLeft, cornerBottom, width, height, w, h)
      : atCorner(w, h, lyricsInset)
  }
  // Give the refractive sampler room around rounded widgets at the screen edge.
  readonly property real refractionInset: theme.refractiveBackdrop && !triangleCorner ? Style.space(8) : 0
  readonly property real cornerMarginX: (triangleCorner ? 0 : Style.space(9) + refractionInset) + Style.space(island.cfg.cornerMarginX ?? 0)
  readonly property real cornerMarginY: (triangleCorner ? 0 : Style.space(4) + gap + refractionInset) + Style.space(island.cfg.cornerMarginY ?? 0)
  readonly property real lyricsGap: Style.space(10)
  readonly property real lyricsPushGap: lyricsGap + (cornerBottom && cornerHatActive ? agentHatSize + Style.space(4) : 0)
  readonly property real lyricsRail: stackedLyrics || pushLyrics
    ? Math.max(0, Math.min(Style.space(176), height - (vertical ? 0 : barSize)
      - 2 * cornerMarginY - (pushLyrics ? lyricsPushGap : lyricsGap) - Math.max(lyricPill.fullH, lyricPill.volumeH) - Style.space(8))) : 0
  readonly property real lyricsInset: stackedLyrics && lyricsRail > 0 ? lyricsRail + lyricsGap : 0
  readonly property real bodyHeightLimit: lyricsBody && corner
    ? (stackedLyrics || pushLyrics ? lyricsRail : Math.max(0, Math.min(maxDepth, height - lyricsReserve.height - cornerMarginY - Style.space(16))))
    : cornerBody
    ? Math.max(0, Math.min(Style.space(640), height - cornerMarginY * 2 - lyricsInset - (vertical ? 0 : barSize)))
    : vertical ? height - Style.space(40) : maxDepth
  function atCorner(w, h, extraY) {
    return IslandGeometry.cornerBox(selectedCorner, edge, width, height, w, h,
      cornerMarginX, cornerMarginY + (extraY || 0), barSize)
  }
  readonly property bool cornerHatActive: cornerShow && droplet && island.cfg.agentDot
    && island.agentsWaiting && !lyricsPushExclusive
  readonly property real agentHatSize: Style.space(28)
  // A top corner makes room below the bar. A bottom corner only uses
  // its spare margin, and never pushes into a reserved lyrics rail.
  property real cornerHatShift: !cornerHatActive ? 0 : cornerBottom
    ? (stackedLyrics || lyricsPushActive ? 0 : Math.max(0, Math.min(Style.space(24), cornerMarginY - Style.space(3))))
    : Math.max(Style.space(24), agentHatSize + Style.space(6) - cornerMarginY)
  Behavior on cornerHatShift {
    enabled: win.morph && !win.island.cueQuiet
    NumberAnimation { duration: Style.duration(290); easing.type: Easing.OutCubic }
  }
  function lyricsDropletBox(w, h) {
    const box = atCorner(w, h, lyricsInset)
    if (pushLyrics && corner && lyricsBody) {
      box.y = IslandGeometry.lyricsPushedDropletY(lyricsUsableTop, lyricsUsableBottom,
        lyricsPushY, body.height, lyricsPushGap, h)
      return box
    }
    box.y = IslandGeometry.lowerCornerForHat(box.y, h, height, cornerHatShift, edge === "bottom" ? barSize : 0)
    return box
  }
  // Move the standalone badges with the pill unless its Rings face already
  // carries that badge. Keep their footprints outside the pointer region.
  function cornerBadge(index, size) {
    var spacing = Style.space(3)
    var offset = Style.space(5) + index * (size + spacing)
    var x = cornerLeft ? lyricPill.x + lyricPill.width + offset : lyricPill.x - offset - size
    return { x: Math.max(0, Math.min(width - size, x)),
      y: Math.round(lyricPill.y + (lyricPill.height - size) / 2), width: size, height: size }
  }
  readonly property bool cornerGlanceShown: island.cfg.floating && !configuredCorner && !compact && !vertical && !island.barHidden
    && !inFullscreen && !expanded && !peeking
  readonly property int cornerGlanceWidth: Style.space(82)
  readonly property int cornerRingHeight: Style.space(52)

  // Where the clock is along the bar, as the island's bar widget found it;
  // the middle of the bar when nothing was reported.
  readonly property var anchorInfo: island.anchorFor(screenName)
  readonly property real clockCenter: anchorInfo ? anchorInfo.center : screenLength / 2
  readonly property real clockLength: anchorInfo ? anchorInfo.length : Style.space(island.clockWidth)

  readonly property bool cornerLabelAllowed: droplet && cornerShow
    && !island.cueQuiet && !peeking && lyricPill.small && lyricPill.shown

  WaitingAgentChip {
    id: waitingChip
    z: 11
    island: win.island
    available: win.cornerShow && win.droplet && win.island.cfg.agentDot && lyricPill.hoverHold
      && lyricPill.expand > 0.72 && !win.cornerVolumeOpen && !win.lyricsExpanded
    animate: win.morph
    fill: lyricPill.restSurface
    outline: win.shellStroke
    readonly property real gap: Style.space(5)
    width: Math.min(implicitWidth, Math.max(0, win.cornerLeft
      ? win.width - lyricPill.x - lyricPill.width - gap : lyricPill.x - gap))
    x: Math.round(win.cornerLeft ? lyricPill.x + lyricPill.width + gap : lyricPill.x - width - gap)
    readonly property real preferredY: win.cornerBottom ? lyricPill.y + gap
      : lyricPill.y + lyricPill.height - height - gap
    readonly property bool coversLyrics: win.lyricsSurface && x + width > body.x && x < body.x + body.width
      && preferredY + height > body.y && preferredY < body.y + body.height
    y: Math.round(Math.max(win.edge === "top" ? win.barSize : 0, Math.min(win.height - height,
      coversLyrics ? (win.cornerBottom ? body.y - height - gap : body.y + body.height + gap) : preferredY)))
    onHoveredChanged: {
      if (hovered) { holdTimer.stop(); lyricPill.hoverHold = true }
      else if (!pillHover.hovered) holdTimer.restart()
    }
    onActivated: (session) => {
      if (session && win.island.agentFocus(session)) return
      win.island.openOn("home", win.screenName, "corner")
    }
  }

  DownloadPopout {
    id: downloadLabel
    z: 10
    available: win.cornerLabelAllowed && win.island.cfg.downloadPopout
    cue: win.island.centerCueKind
    animate: win.morph
    text: win.island.tr("downloadComplete")
    fill: lyricPill.restSurface
    outline: win.shellStroke
    width: Math.min(implicitWidth, Math.max(0, win.cornerLeft
      ? win.width - lyricPill.x - lyricPill.width - inset : lyricPill.x - inset))
    readonly property real gap: Style.space(5)
    readonly property real inset: gap + Style.space(4) * opacity
    x: win.cornerLeft ? lyricPill.x + lyricPill.width + inset
      : Math.max(0, lyricPill.x - width - inset)
    y: Math.round(lyricPill.y + (lyricPill.height - height) / 2)
  }

  DownloadPopout {
    id: usbLabel
    z: 10
    available: win.cornerLabelAllowed
    expectedCue: "usbAdded"
    cue: win.island.usbCapacity ? win.island.centerCueKind : ""
    animate: win.morph
    text: win.island.usbCapacity
    fill: lyricPill.restSurface
    outline: win.shellStroke
    readonly property bool stacked: win.island.cfg.cornerExpand === "list"
    readonly property real inset: Style.space(5) + Style.space(5) * opacity
    readonly property var box: IslandGeometry.cornerLabelBox(lyricPill.x, lyricPill.y,
      lyricPill.width, lyricPill.height, win.width, win.height, implicitWidth, height, inset,
      stacked, win.cornerLeft, win.edge === "top" ? win.barSize : 0)
    width: box.width
    x: box.x
    y: box.y
  }

  readonly property bool morph: island.animate && island.cfg.motionStyle !== "minimal"
  onMorphChanged: if (!morph && !lyricsSurface) lyricsOrigin = false

  // Appearance controls paint, not motion. Keep one timing path so switching
  // materials never adds an extra transform or fades the controls twice.
  function interactionTime(ms) { return Style.duration(Math.round(ms * (soft ? 1.2 : 1))) }
  readonly property bool soft: island.cfg.motionStyle === "soft"
  function requestHover(initialPage) { return island.hoverPanel(screenName, initialPage) }
  function endHover() { island.leavePanel(screenName) }
  Connections {
    target: win.island
    function onOpenAnchorChanged() {
      if (win.island.openAnchor !== "corner" && win.island.panelScreen === win.screenName) win.cornerPanelSeed = null
    }
    function onCornerPanelRequested(screen) {
      if (screen !== win.screenName || !win.cornerShow || !lyricPill.visible) return
      win.cornerPanelSeed = { x: lyricPill.x, y: lyricPill.y, width: lyricPill.width, height: lyricPill.height }
      if (win.morph && win.mode !== "open") body.seedFromCorner(win.cornerPanelSeed)
    }
    function onPanelCloseRequested() {
      enterTimer.stop()
      leaveTimer.stop()
      win.dismissDropletHover()
    }
    function onFocusTestStarted() {
      enterTimer.stop()
      leaveTimer.stop()
      win.endHover()
    }
  }

  // Moving the bar moves the window away from under the pointer without a
  // leave event, so a hover that was open would stay stuck open.
  function clearCornerHover() {
    enterTimer.stop(); leaveTimer.stop(); endHover()
    dismissDropletHover()
  }
  function dismissDropletHover() {
    holdTimer.stop(); lyricPill.hoverHold = false; cornerVolumeOpen = false
  }
  onEdgeChanged: clearCornerHover()
  onSelectedCornerChanged: clearCornerHover()
  readonly property bool expanded: screenName !== "" && island.panelScreen === screenName
  readonly property int gap: island.cfg.floating ? Style.space(7) : 0
  readonly property var focused: island.cfg.statusFullscreen === "all" ? null : ToplevelManager.activeToplevel
  readonly property bool inFullscreen: !!focused && focused.fullscreen && focused.screens.includes(screen)
  readonly property bool urgentPeek: (island.peekReason === "notification" && island.notify?.current?.urgency === 2)
    || ((island.peekReason === "battery" || island.peekReason === "batteryCritical") && island.batteryNote === "batteryLow")
  // Keep the corner's surface mounted for a battery cue, instead of replacing
  // it with a full clock peek. Fullscreen critical alerts retain their fallback.
  readonly property bool cornerBattery: !expanded && droplet && statusLoader.implicitWidth > 0
    && (island.centerCueKind === "batteryCritical" || island.centerCueKind === "batteryLow")
    && !lyricPill.hoverHold && !cornerVolumeOpen
  readonly property bool peeking: !expanded && !cornerReturning && island.peeking && !cornerBattery && (!inFullscreen
    || (island.cfg.statusFullscreen === "critical" && urgentPeek))
  readonly property bool hasStrip: island.cfg.statusStrip
    && (!vertical || fixedCorner) && !island.barHidden && !inFullscreen
  property bool lyricsExpanded: false
  property real lyricsHoverWidth: 0
  readonly property bool lyricsPlayerVisible: expanded && lyricsExpanded && island.hasMedia
  // Preserve the lyrics origin through the last frame of a close. The
  // logical target (hover, focus, input) still changes immediately.
  property bool lyricsOrigin: false
  readonly property bool lyricsSurface: lyricsExpanded || (mode === "peek" && island.peekReason === "lyrics")
  readonly property bool lyricsBody: lyricsSurface || (mode === "closed" && lyricsOrigin && morph
    && (body.width > 0.5 || body.height > 0.5))
  onLyricsSurfaceChanged: if (lyricsSurface) lyricsOrigin = true
  readonly property real playerWidth: Math.min(openWidth, Math.max(Style.space(246), lyricsHoverWidth))
  readonly property bool keepLyricsPlayer: lyricsPlayerVisible
    || (morph && mode === "closed" && lyricsOrigin && body.resizing && !!lyricsPlayerLoader.item && island.hasMedia)
  readonly property bool lyricStrip: hasStrip && lyricsSurface
  readonly property bool lyricsPushActive: pushLyrics && corner && lyricsSurface
  readonly property bool lyricsPushExclusive: lyricsPushActive && lyricsExpanded
  readonly property real lyricsUsableTop: cornerMarginY + (edge === "top" ? barSize : 0)
  readonly property real lyricsUsableBottom: height - cornerMarginY - (edge === "bottom" ? barSize : 0)
  FontMetrics {
    id: lyricFontMetrics
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }
  readonly property real lyricsPushY: IslandGeometry.lyricsPushTop(
    lyricsUsableTop, lyricsUsableBottom,
    cornerBottom, lyricsRail, glance.implicitHeight,
    Math.max(Style.space(66), lyricFontMetrics.height + lyricFontMetrics.lineSpacing + 2 * lyricsPad),
    Math.max(lyricPill.fullH, lyricPill.volumeH), lyricsPushGap)
  readonly property var lyricsReserve: atCorner(lyricPill.fullW, lyricPill.fullH, lyricsInset)
  function lyricsBox(w, h) {
    if (pushLyrics && corner) {
      const box = atCorner(w, h)
      return { x: box.x, y: Math.round(lyricsPushY) }
    }
    if (corner || stackedLyrics) return IslandGeometry.lyricsNextToCorner(lyricsReserve, width, height, w, h, lyricsGap,
      cornerLeft, cornerBottom, stackedLyrics, openWidth)
    return IslandGeometry.lyricsNextToClock(edge, width, height, clockCenter, clockLength,
      barSize + gap, w, h, lyricsGap, island.cfg.lyricsSide === "left", openWidth, notchDepth)
  }
  Connections {
    target: win.island
    function onPinnedChanged() { if (win.island.pinned) win.lyricsExpanded = false }
    function onHasMediaChanged() {
      if (win.lyricsExpanded && !win.island.hasMedia) win.endHover()
    }
  }
  // Corner mode: the status and lyric pills rest in the top-right corner
  // instead of widening the notch, and glide back for events.
  readonly property bool corner: island.cfg.cornerMode && hasStrip
  // Docked: resting in the corner. Events splash it out; it splashes back in after.
  readonly property bool cornerStrip: corner && (mode === "closed" || lyricStrip) && statusLoader.implicitWidth > 0
  readonly property bool cornerShow: cornerStrip
  property bool cornerVolumeOpen: false
  onCornerShowChanged: if (!cornerShow) cornerVolumeOpen = false
  onInFullscreenChanged: if (inFullscreen) cornerVolumeOpen = false
  readonly property bool sideOpen: corner && mode === "open" && island.openAnchor === "corner"
  readonly property bool droplet: corner && island.cfg.cornerDroplet
  // An eligible compact strip can discover dynamic icons even before it has a width.
  readonly property bool compactEligible: hasStrip && !island.cfg.cornerMode && !island.cfg.floating && mode === "closed"
  readonly property bool compact: compactEligible && statusLoader.implicitWidth > 0
  readonly property string mode: expanded ? "open" : (peeking ? "peek" : "closed")

  // Closed island: a sliver of the bar under the clock (the notch), and with
  // idleNotch "hour", "day" or "battery" a thin thread that fills with it, and
  // "icon" a small icon (a plain notch when it can't be drawn).
  readonly property string clockIdleMode: IslandIdle.clockIdleMode(mode, lyricsSurface || cornerBody)
  readonly property string idleLook: cornerGlanceShown || compact || inFullscreen ? "none" : IslandIdle.look(island.idleNotch, clockIdleMode, island.barHidden, island.idleBusy,
    island.hasBattery, island.iconAvailable && !notchIcon.failed)
  readonly property bool notchShown: idleLook !== "none"
  onIconLookChanged: if (!iconLook) notchIcon.reset()
  readonly property bool iconLook: idleLook === "icon"
  readonly property int notchDepth: iconLook ? Style.space(18) : Style.space(4)
  readonly property int notchEar: iconLook ? Style.space(4) : Style.space(2)
  readonly property int notchLength: Math.max(iconLook ? Style.space(32) : Style.space(28),
    Math.min(Style.space(64), Math.round(clockLength) - 2 * notchEar))
  // The dots hang from the notch when it is there.
  readonly property int dotsFrom: barSize + gap + Style.space(3)
    + (compact && !cornerGlanceShown ? targetHeight : 0) + (notchShown ? notchDepth : 0)
  onModeChanged: {
    if (mode !== "open") lyricsExpanded = false
    if (mode === "peek" || (mode === "open" && island.openAnchor !== "corner")) cornerPanelSeed = null
    if ((mode !== "closed" || !morph) && !lyricsSurface) lyricsOrigin = false
    if (mode === "open" && !lyricsExpanded) keepOpen = true
    else if (mode === "peek") keepPeek = true
    if (mode !== "open") openRelease.restart()
    if (mode !== "peek") peekRelease.restart()
  }

  // Prewarm while hovering and keep the open view briefly for quick reopens.
  // Finish a cold load immediately when the user opens the island.
  property bool keepOpen: false
  function prewarm() {
    if (keepOpen) return
    keepOpen = true
    openRelease.restart()
  }
  property bool keepPeek: false
  Timer {
    id: openRelease
    interval: 6000
    onTriggered: win.keepOpen = win.mode === "open"
  }
  Timer { id: peekRelease; interval: 1000; onTriggered: win.keepPeek = win.mode === "peek" }
  readonly property Item openView: openLoader.item
  readonly property Item peekView: peekLoader.item

  readonly property real lyricsPad: Style.spacing.lg
  readonly property Item activeView: mode === "open" ? (lyricsExpanded ? lyricsPlayerLoader.item : openView)
    : (mode === "peek" ? peekView : null)
  readonly property real targetWidth: cornerGlanceShown ? cornerGlanceWidth : compact ? Math.min(openWidth, statusLoader.implicitWidth + Style.space(32)) : !activeView ? 0
    : (lyricsPlayerVisible ? playerWidth
      : mode === "open" ? openWidth : Math.min(openWidth, activeView.implicitWidth + 2 * Style.spacing.xxl))
  readonly property real targetHeight: cornerGlanceShown ? cornerRingHeight
    : compact ? statusLoader.implicitHeight + Style.space(14) : !activeView ? 0
    : Math.min(bodyHeightLimit, activeView.implicitHeight + 2 * (mode === "open" && !lyricsExpanded ? pad : lyricsPad))
  readonly property real targetAlong: bodyVertical ? targetHeight : targetWidth
  readonly property real targetAcross: bodyVertical ? targetWidth : targetHeight

  // The body centers on the clock but never runs off the screen; it glides
  // when a page change resizes it next to a screen corner.
  readonly property real wantedCenter: sideOpen
    ? screenLength - Style.space(10) - ear - targetAlong / 2
    : IslandGeometry.clampCenter(clockCenter,
        Math.max(targetAlong, vertical ? 0 : openWidth) + 2 * ear, screenLength, Style.space(8))
  property real bodyCenter: wantedCenter
  Behavior on bodyCenter {
    enabled: win.morph
    NumberAnimation {
      duration: Style.duration(150)
      easing.type: Easing.OutCubic
    }
  }

  function place(alongStart, alongLen, acrossFrom, acrossLen) {
    return IslandGeometry.rect(edge, width, height, alongStart, alongLen, acrossFrom, acrossLen)
  }

  anchors {
    top: win.fixedCorner || win.edge === "top" || win.vertical
    bottom: win.fixedCorner || win.edge === "bottom" || win.vertical
    left: win.fixedCorner || win.edge === "left" || !win.vertical
    right: win.fixedCorner || win.edge === "right" || !win.vertical
  }
  implicitHeight: vertical ? 0 : barSize + gap + maxDepth
  implicitWidth: vertical ? barSize + gap + maxDepth : 0
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "omarchy-island"
  // Keep the clock hit area above replacement bars mounted after Island.
  WlrLayershell.layer: WlrLayer.Overlay
  // Exclusive while a text field in the island is being edited or after
  // `island keyboard`; on demand (a click hands it over) while pinned with
  // keyboard navigation on; never while it's only hovered open, so the
  // island doesn't take the keyboard from the window you were typing in.
  WlrLayershell.keyboardFocus: !expanded ? WlrKeyboardFocus.None
    : (island.wantsKeyboard || island.keyboardGrab ? WlrKeyboardFocus.Exclusive
      : (island.pinned && island.keyboardNav ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None))

  // Hover-only panels already close on leave. Grabbing those (or passive
  // notifications) would steal keyboard focus from the app below.
  HyprlandFocusGrab {
    id: outsideClickGrab
    active: win.expanded ? win.island.pinned || win.island.wantsKeyboard : win.cornerVolumeOpen && !win.island.isOpen
    windows: [win]
    onCleared: win.island.closePanel()
  }

  // The input region follows the island's *final* size, not the animated
  // one. If it shrank under a still pointer the compositor would send a
  // leave without a matching enter, which is what made the first version
  // snap shut a second after opening. Over the bar only the clock is
  // covered, so its neighbours (world clock, weather...) stay clickable
  // with the island open.
  mask: Region {
    Region { item: outsideClickGrab.active ? null : edgeZone }
    Region { item: outsideClickGrab.active ? null : stripZone }
    Region { item: clockZone }
    Region { item: worldZone }
    Region { item: weatherZone }
    Region { item: islandZone }
    Region { item: !lyricPill.enabled || lyricPill.triangularMask || win.lyricsPushExclusive ? null : lyricPill }
    Region { item: waitingChip.visible && waitingChip.enabled ? waitingChip : null }
    TriangleBand { band: 0 }
    TriangleBand { band: 1 }
    TriangleBand { band: 2 }
    TriangleBand { band: 3 }
    TriangleBand { band: 4 }
    TriangleBand { band: 5 }
  }

  // The compositor mask uses inscribed bands; the transparent diagonal
  // half of the resting triangle should never swallow clicks.
  component TriangleBand: Region {
    required property int band
    readonly property real step: lyricPill.height / 7
    readonly property real offset: band * step
    readonly property int span: Math.max(0, Math.floor(lyricPill.width * (1 - (band + 1) / 7) - 2))
    x: Math.round(lyricPill.x + (win.cornerLeft ? 1 : lyricPill.width - span - 1))
    y: Math.round(lyricPill.y + (win.cornerBottom ? lyricPill.height - offset - step : offset))
    width: lyricPill.triangularMask ? span : 0
    height: lyricPill.triangularMask ? Math.ceil(step) : 0
  }

  Item {
    id: edgeZone
    readonly property real len: win.hotZones && !win.fixedCorner && win.island.overClock ? win.clockLength + Style.space(100) : 0
    readonly property var r: win.place(win.clockCenter - len / 2, len, 0, len > 0 ? win.edgeThickness : 0)
    x: r.x; y: r.y; width: r.width; height: r.height
  }

  Item {
    id: stripZone
    readonly property real len: win.hotZones && !win.fixedCorner ? win.stripLength : 0
    readonly property var r: win.place(win.clockCenter - len / 2, len, win.barSize, len > 0 ? win.stripDepth + win.gap : 0)
    x: r.x; y: r.y; width: r.width; height: r.height
  }

  // Covers the clock so hovering it opens the island. Clicks that would have
  // reached the clock are handled here: left goes to the island (pin, the
  // calendar, notifications or Omarchy panel), right and middle are
  // passed on to the clock.
  MouseArea {
    id: clockZone
    readonly property real len: !win.inFullscreen && win.island.overClock && win.barSize > 0 ? win.clockLength : 0
    readonly property var r: win.place(win.clockCenter - len / 2, len, 0, len > 0 ? win.barSize : 0)
    x: r.x; y: r.y; width: r.width; height: r.height
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onPressed: (mouse) => {
      if (mouse.button === Qt.RightButton)
        Quickshell.execDetached(["omarchy-shell", "omarchy.clock", "cycleFormat"])
      else if (mouse.button === Qt.MiddleButton)
        Quickshell.execDetached(["omarchy-menu-timezone"])
      else {
        // A second tap must close even while the pointer is still over the date.
        enterTimer.stop()
        leaveTimer.stop()
        win.island.clockClicked(win.screenName)
        win.endHover()
      }
    }
  }

  // Omarchy's world clock and weather beside the clock (barClicks): a left
  // click opens the island's World page, a middle click still opens their
  // own popup, and a right click does what it does on Omarchy's widget.
  // Hovering them doesn't open the island.
  readonly property var sideZones: island.sideZonesFor(screenName)
  function sideZone(id) {
    for (var i = 0; i < sideZones.length; i++) if (sideZones[i].id === id) return sideZones[i]
    return null
  }
  readonly property bool sideHovered: worldZone.containsMouse || weatherZone.containsMouse
  onSideHoveredChanged: {
    if (sideHovered) {
      prewarm()
      enterTimer.stop()
      if (!island.wantsKeyboard) leaveTimer.restart()
    } else if (hover.hovered) {
      leaveTimer.stop()
      if (!expanded) enterTimer.restart()
    }
  }

  component SideZone: MouseArea {
    id: zone
    property string widgetId: ""
    readonly property var info: win.barSize > 0 ? win.sideZone(widgetId) : null
    readonly property real len: info ? info.length : 0
    readonly property var r: win.place((info ? info.center : 0) - len / 2, len, 0, len > 0 ? win.barSize : 0)
    signal secondary(int button)
    x: r.x; y: r.y; width: r.width; height: r.height
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onPressed: (mouse) => {
      if (mouse.button === Qt.MiddleButton) {
        Quickshell.execDetached(["omarchy-shell", zone.widgetId, "toggle"])
      } else if (mouse.button === Qt.RightButton) {
        zone.secondary(mouse.button)
      } else if (zone.info) {
        enterTimer.stop()
        win.island.openOn(zone.info.page, win.screenName, "clock")
        if (!win.island.pinned) win.endHover()
      }
    }
  }

  SideZone {
    id: worldZone
    widgetId: "omarchy.elsewhen"
    onSecondary: Quickshell.execDetached(["omarchy-shell", "omarchy.elsewhen", "refresh"])
  }
  SideZone {
    id: weatherZone
    widgetId: "omarchy.weather"
    onSecondary: Quickshell.execDetached(["sh", "-c", "omarchy-notification-send \"$(omarchy-weather-status)\""])
  }

  // Only the island itself, from the bar's inner edge inwards.
  Item {
    id: islandZone
    readonly property bool active: win.mode !== "closed" || win.compact
    readonly property real len: active ? Math.ceil(win.targetAlong) + (win.island.cfg.floating ? 0 : 2 * win.ear) : 0
    readonly property var lyricRect: win.lyricsSurface ? win.lyricsBox(Math.ceil(win.targetWidth), Math.ceil(win.targetHeight)) : null
    readonly property var r: lyricRect
      ? ({ x: lyricRect.x, y: lyricRect.y, width: Math.ceil(win.targetWidth), height: Math.ceil(win.targetHeight) })
      : win.cornerBody ? win.cornerPanelBox(active ? Math.ceil(win.targetWidth) : 0, active ? Math.ceil(win.targetHeight) : 0)
      : win.place(win.bodyCenter - len / 2, len, win.barSize, active ? win.gap + Math.ceil(win.targetAcross) : 0)
    x: r.x; y: r.y; width: r.width; height: r.height
  }

  // A short dwell before opening, so sweeping across the bar doesn't flash
  // the island; leaving gets a grace period so brushing the edge while
  // reaching for a control doesn't snap it shut.
  Timer {
    id: enterTimer
    // Only the clickable status row needs a grace period. Never delay the date.
    interval: win.compact && stripHover.hovered
      ? Math.max(win.island.hoverDelay, 340) : win.island.hoverDelay
    onTriggered: win.requestHover()
  }
  Timer {
    id: leaveTimer
    interval: 110
    onTriggered: win.endHover()
  }

  // The keyboard mode (`notifications keyboard`): while it lasts the window
  // has the keyboard (wantsKeyboard) and every key comes here, by name.
  Item {
    id: keyCatcher
    readonly property bool active: win.island.keyboardMode && win.expanded
    onActiveChanged: if (active) Qt.callLater(function() { if (keyCatcher.active) keyCatcher.forceActiveFocus() })
    Keys.onPressed: (event) => {
      var name = win.keyName(event)
      if (name && win.island.keyboardPress(name)) event.accepted = true
    }
  }
  function keyName(event) {
    switch (event.key) {
    case Qt.Key_Up: return "up"
    case Qt.Key_Down: return "down"
    case Qt.Key_Tab: return "tab"
    case Qt.Key_Backtab: return "backtab"
    case Qt.Key_Return:
    case Qt.Key_Enter: return "enter"
    case Qt.Key_Delete: return "delete"
    case Qt.Key_Backspace: return "backspace"
    case Qt.Key_Escape: return "escape"
    }
    // Letters and digits as typed, but not shortcuts.
    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return ""
    return event.text.length === 1 ? event.text : ""
  }

  function openHoveredPeek() {
    // Claiming a display opens the panel and can synchronously dismiss a peek.
    const reason = island.peekReason
    if (reason === "lyrics") {
      // The compact card and the expanded player share their resting width.
      lyricsHoverWidth = targetWidth
      lyricsExpanded = true
    }
    const page = reason === "notification" && island.pages.includes("notifications") ? "notifications"
      : reason === "agent" || reason === "agentWaiting" ? "home" : ""
    if (!requestHover(page)) {
      lyricsExpanded = false
      return
    }
    if (reason === "lyrics" && lyricsPushActive) dismissDropletHover()
  }

  HoverHandler {
    id: hover
    onHoveredChanged: {
      // The detached controls own their hover. Opening Home would remove
      // the target before the user could click or reveal transfer speed.
      if (hovered && ((lyricPill.visible && lyricPill.contains(lyricPill.mapFromItem(win.contentItem, point.position)))
          || (waitingChip.visible && waitingChip.contains(waitingChip.mapFromItem(win.contentItem, point.position))))) return
      if (hovered && !win.lyricsSurface) win.prewarm()
      if (hovered && win.sideHovered) {
        // Resting on the world clock or weather: no opening.
      } else if (hovered) {
        leaveTimer.stop()
        win.island.refreshAnchors()
        if (win.peeking && win.peekView?.interactiveNote) return
        if (win.peeking && (win.island.peekReason !== "lyrics"
          || islandZone.contains(islandZone.mapFromItem(win.contentItem, point.position)))) {
          win.openHoveredPeek()
        } else if (!win.compact || win.island.hoverOpen) enterTimer.restart()
      } else {
        enterTimer.stop()
        // A text field being edited keeps the island up.
        if (!win.island.wantsKeyboard) leaveTimer.restart()
      }
    }
  }

  // Closed island: the island's silhouette in miniature just past the bar,
  // under the clock, so it is clear the island is there. Not part of the
  // input region: it takes no clicks (with hoverOpen the hot strip under the
  // clock covers it).
  Item {
    id: notch
    readonly property var r: win.place(win.clockCenter - win.notchLength / 2, win.notchLength,
      win.barSize + win.gap, win.notchDepth)
    x: r.x; y: r.y; width: r.width; height: r.height
    opacity: win.notchShown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { enabled: win.island.animate; NumberAnimation { duration: Style.duration(180) } }

    Rectangle {
      anchors.fill: parent
      visible: win.island.cfg.floating && !win.cornerGlanceShown
      radius: Math.min(width / 2, height / 2, win.radius)
      color: win.surface
      border.color: win.shellStroke
      border.width: win.shellStrokeWidth
      Loader {
        anchors.fill: parent
        active: parent.visible && theme.liquid && !theme.refractiveBackdrop && theme.rim > 0
        sourceComponent: GlassRim {
          radius: Math.min(width / 2, height / 2, win.radius)
          intensity: theme.rimReflection
        }
      }
    }

    IslandShape {
      visible: !win.island.cfg.floating && bodyWidth > 0.5 && bodyHeight > 0.5
      edge: win.edge
      bodyWidth: win.notchLength
      bodyHeight: win.notchDepth
      radius: win.iconLook ? Style.space(6) : win.notchEar
      ear: win.notchEar
      fillColor: theme.glass || theme.liquid ? theme.pill : theme.edge
      fillColorEnd: theme.pill
      fadeLength: win.notchDepth
      strokeColor: win.shellStroke
      strokeWidth: win.shellStrokeWidth
    }

    // Thread (hour, day or battery): 1 px that grows along the notch. The
    // clock ones move a pixel or two per tick, the battery one when the level
    // changes; no animation. Low battery uses the urgent colour.
    Rectangle {
      readonly property int inset: Style.space(3)
      readonly property real fraction: win.island.idleFraction
      readonly property int len: IslandIdle.threadLength(fraction, win.notchLength - 2 * inset, Style.space(2))
      readonly property var r: IslandGeometry.rect(win.edge, notch.width, notch.height, inset, len,
        Math.floor(win.notchDepth / 2), Style.spacing.hairline)
      visible: win.idleLook === "hour" || win.idleLook === "day" || win.idleLook === "battery"
      x: r.x; y: r.y; width: r.width; height: r.height
      radius: Math.min(width, height) / 2
      color: win.island.idleLow ? Commons.Color.urgent : Commons.Color.accent
      opacity: 0.85
    }

    // Icon (idleNotch "icon"): in the notch's inner rect. It does not yield to
    // busy; the dots hang below the notch. Only loaded with that setting.
    IdleIcon {
      id: notchIcon
      anchors.centerIn: parent
      builtin: win.island.idleNotch === "icon" ? win.island.iconBuiltin : ""
      source: win.island.idleNotch === "icon" ? win.island.iconUrl : ""
      tinted: win.island.iconTinted
      tint: Commons.Color.accent
      // No blue in the palette (foreground, background, accent, urgent, muted):
      // the glasses' dot takes the accent too. One line to change.
      detailTint: Commons.Color.foreground
      along: win.notchLength - 2 * Style.space(6)
      across: win.notchDepth - 2 * Style.space(3)
      vertical: win.vertical
      visible: win.iconLook
      onFailedChanged: if (failed) console.warn("island: the notch icon could not be drawn; showing the plain notch")
    }
    Connections {
      target: win.island
      function onIdleGlance() { if (win.iconLook && win.island.animate) notchIcon.glance() }
    }
  }

  // Unread notifications while the island is closed: a small dot just
  // past the bar, under the clock. Not part of the input region.
  Rectangle {
    readonly property bool lit: win.mode === "closed" && !win.inFullscreen && (!win.compact || !statusLoader.item?.order.includes("alerts")) && win.island.cfg.notifyBadge
      && win.island.notificationsLive && win.island.unread > 0 && !win.island.barHidden && !win.cornerGlanceShown
      && !(win.cornerShow && win.droplet && glance.rings && glance.centreCount)
    readonly property int d: Style.space(6)
    readonly property var r: win.fixedCorner && win.cornerShow ? win.cornerBadge(0, d)
      : win.place(win.clockCenter - d / 2, d, win.dotsFrom, d)
    x: r.x; y: r.y; width: d; height: d
    radius: d / 2
    color: Commons.Color.accent
    opacity: lit ? 0.9 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(180) } }
  }

  // Microphone (orange) and camera (green) in use, just past the bar beside
  // the unread dot, like a phone's. Themes can recolour them in shell.toml:
  // [island] mic = "<color>", camera = "<color>".
  Repeater {
    model: [
      { on: win.island.micInUse, color: Commons.Color.composed("island.mic", "island.mic-alpha", Commons.Color.warning, 1) },
      { on: win.island.cameraInUse, color: Commons.Color.composed("island.camera", "island.camera-alpha", Commons.Color.accent, 1) }
    ]
    Rectangle {
      required property var modelData
      required property int index
      readonly property bool lit: win.mode === "closed" && !win.inFullscreen && modelData.on && !win.island.barHidden
      readonly property int d: Style.space(6)
      readonly property var r: win.fixedCorner && win.cornerShow ? win.cornerBadge(1 + index, d)
        : win.place(win.clockCenter + Style.space(8) + index * (d + Style.space(3)), d, win.dotsFrom, d)
      x: r.x; y: r.y; width: d; height: d
      radius: d / 2
      color: modelData.color
      opacity: lit ? 1 : 0
      visible: opacity > 0
      Behavior on opacity { enabled: win.island.animate; NumberAnimation { duration: Style.duration(180) } }
    }
  }

  // A separate layer keeps the crown above the droplet, out of its input
  // mask and its rounded menu clip.
  AgentHat {
    id: cornerHat
    z: 12
    visible: opacity > 0 && y >= (win.edge === "top" ? win.barSize : 0)
    opacity: win.cornerHatActive ? 1 : 0
    x: lyricPill.x + (lyricPill.width - width) / 2
    y: lyricPill.y - height - Style.space(3)
    size: win.agentHatSize
    agent: win.island.waitingAgents?.[0]?.agent ?? ""
    label: visible ? win.island.tr("agentWaiting", displayName) : ""
    styleChoice: win.island.cfg.agentHatStyle ?? "agent"
    levitating: true
    animate: win.morph && !theme.refractiveBackdrop
    muted: win.island.cueQuiet
    Behavior on opacity { enabled: win.morph; NumberAnimation { duration: Style.duration(150) } }
  }

  // The clock retains its small badge if no corner droplet is showing.
  AgentHat {
    readonly property bool lit: win.mode === "closed" && !win.inFullscreen && win.island.cfg.agentDot
      && win.island.agentsWaiting && !win.island.barHidden
      && !win.cornerGlanceShown && !(win.cornerShow && win.droplet)
    readonly property var r: win.fixedCorner && win.cornerShow ? win.cornerBadge(3, size)
      : win.place(win.clockCenter - Style.space(12) - size, size, win.dotsFrom, size)
    x: r.x; y: r.y
    agent: win.island.waitingAgents?.[0]?.agent ?? ""
    styleChoice: win.island.cfg.agentHatStyle ?? "agent"
    label: lit ? win.island.tr("agentWaiting", displayName) : ""
    muted: win.island.cueQuiet
    opacity: lit ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { enabled: win.morph; NumberAnimation { duration: Style.duration(180) } }
  }

  // A sibling keeps the liquid outside the pill's clip and pointer mask.
  LiquidLens {
    id: dockLens
    island: win.island
    docked: true
    showCornerActivity: win.island.cfg.ringActivity
    ringSize: glance.implicitHeight
    crown: 0
    width: ringSize + Style.space(12)
    height: ringSize + crown + Style.space(74)
    // Use the same fixed corner as the collapsed badge, not the clock-side
    // position the hover/lyrics transition may still be animating from.
    readonly property var restBox: win.fixedCorner
      ? win.lyricsDropletBox(glance.implicitWidth, glance.implicitHeight) : null
    x: Math.round(restBox ? restBox.x + (restBox.width - width) / 2
      : lyricPill.cornerX + (lyricPill.width - width) / 2)
    y: Math.round(restBox ? (win.cornerBottom ? restBox.y + restBox.height + crown - height : restBox.y - crown)
      : (win.cornerBottom ? lyricPill.cornerY + lyricPill.height + crown - height : lyricPill.cornerY - crown))
    inverted: win.cornerBottom
    readonly property bool engaged: win.cornerStrip && win.droplet && !win.lyricsPushActive
      && lyricPill.visible && lyricPill.shown && glance.rings
    visible: engaged && opacity > 0
    opacity: engaged ? (1 - panelMix) * lyricPill.opacity * (1 - lyricPill.batteryMix) : 0
    readonly property real panelMix: Math.min(1, lyricPill.expand / 0.48)
    surface: lyricPill.restSurface
    outline: win.shellStroke
    outlineWidth: win.shellStrokeWidth
  }

  Loader {
    x: lyricPill.x; y: lyricPill.y
    width: glance.implicitWidth; height: glance.implicitHeight
    active: dockLens.visible && !dockLens.timerActive && theme.liquid && !theme.refractiveBackdrop && theme.rim > 0
    opacity: dockLens.opacity
    sourceComponent: GlassRim { radius: height / 2; intensity: theme.rimReflection }
  }

  Rectangle {
    id: lyricPill
    readonly property int margin: Style.space(10)
    readonly property bool shown: (win.lyricStrip || win.cornerShow) && statusLoader.implicitWidth > 0
    // Keep the corner anchor until the outgoing pixels are gone.
    readonly property real dock: win.corner && (win.cornerStrip || opacity > 0) ? 1 : 0
    // Splash: pops in with an overshoot, shrinks away quickly.
    property real pop: 1
    // Ease out on the way in, ease in on the way out, no bounce.
    NumberAnimation { id: popIn; target: lyricPill; property: "pop"; from: 0.9; to: 1
      duration: win.interactionTime(145); easing.type: Easing.OutCubic }
    NumberAnimation { id: popOut; target: lyricPill; property: "pop"; to: 0.94
      duration: win.interactionTime(110); easing.type: Easing.InCubic }
    onShownChanged: if (win.morph) { if (shown) { popOut.stop(); popIn.restart() } else { popIn.stop(); popOut.restart() } }
    // Corner to beside-the-body while staying visible: splash in again at the new spot.
    readonly property bool atCorner: dock > 0
    onAtCornerChanged: if (win.morph && shown) { popOut.stop(); popIn.restart() }
    property real separation: shown ? 1 : 0
    Behavior on separation {
      enabled: win.island.animate && win.morph
      NumberAnimation {
        duration: Style.duration(lyricPill.shown ? 230 : 115)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
      }
    }
    // Droplet mode: a small circle that swells to the full pill under the pointer.
    property bool hoverHold: false
    readonly property bool small: win.droplet && dock > 0 && !hoverHold && !win.cornerVolumeOpen
    readonly property bool triangularMask: win.triangleCorner && win.cornerShow && visible && expand < 0.04 && batteryMix === 0 && !win.lyricsPushExclusive
    HoverHandler {
      id: pillHover
      enabled: !win.cornerBattery && lyricPill.batteryMix === 0
      onHoveredChanged: {
        if (hovered) { holdTimer.stop(); lyricPill.hoverHold = true }
        else if (!waitingChip.hovered) holdTimer.restart()
      }
    }
    // The droplet itself: a click opens the notifications at the corner.
    TapHandler {
      enabled: win.droplet && win.cornerStrip && !win.cornerVolumeOpen && lyricPill.batteryMix === 0
        && lyricPill.expand < 0.85
      gesturePolicy: TapHandler.WithinBounds
      onTapped: {
        win.island.openOn("notifications", win.screenName, "corner")
      }
    }
    Timer {
      id: holdTimer
      interval: waitingChip.visible ? Math.max(300, win.island.cfg.cornerHold ?? 400) : win.island.cfg.cornerHold ?? 400
      onTriggered: {
        if (volumeControls.item?.dragging || waitingChip.hovered) return
        lyricPill.hoverHold = false
        win.cornerVolumeOpen = false
      }
    }
    // One continuous morph: 0 is the droplet, 1 the full pill. Size, corner
    // roundness and both faces all follow this single value, so the droplet
    // swells into the pill and settles back without a swap. Ease-out, no bounce.
    property real expand: small ? 0 : 1
    Behavior on expand {
      enabled: win.island.animate && win.morph && win.droplet
      NumberAnimation {
        id: expandMotion
        duration: win.interactionTime(lyricPill.small ? 115 : 150)
        easing.type: Easing.Bezier
        easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
      }
    }
    // Every layout replaces the face with controls. Dropdowns also grow
    // inward on the vertical axis; the face is never a permanent header.
    readonly property bool down: win.droplet && win.island.cfg.cornerExpand === "list"
    readonly property real flip: win.cornerBottom ? -1 : 1
    readonly property real inwardGrowth: down ? 2 * (statusLoader.item?.iconGap ?? Style.space(6)) : 0
    readonly property real stripInlinePad: statusLoader.item?.inlinePad ?? Style.space(15)
    readonly property real stripCrossPad: statusLoader.item?.crossPad ?? Style.space(7)
    readonly property real fullW: Math.max(win.droplet ? glance.implicitWidth : 0,
      statusLoader.implicitWidth + 2 * (down ? stripCrossPad : stripInlinePad))
    readonly property real fullH: Math.max(statusLoader.implicitHeight + 2 * stripCrossPad,
      win.droplet ? glance.implicitHeight + inwardGrowth : 0)
    // Keep the outer edge anchored; the same surface fattens into the slider.
    property real volumeMix: win.cornerVolumeOpen ? 1 : 0
    Behavior on volumeMix {
      enabled: win.morph && lyricPill.shown
      NumberAnimation { id: volumeMotion; duration: win.interactionTime(165); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }
    // A stacked slider shares the same centerline and width as its icons.
    readonly property real volumeW: down ? fullW : Math.max(fullW, Style.space(216))
    readonly property real volumeH: Math.max(fullH, Style.space(down ? 164 : 54))
    readonly property real volumeGrowthX: (volumeW - fullW) * volumeMix
    readonly property real volumeGrowthY: (volumeH - fullH) * volumeMix
    property real batteryMix: win.cornerBattery ? 1 : 0
    Behavior on batteryMix {
      enabled: win.morph && win.island.animate
      NumberAnimation { id: batteryMotion; duration: Style.duration(win.cornerBattery ? 180 : 150); easing.type: Easing.OutCubic }
    }
    readonly property real regularW: glance.implicitWidth + (fullW - glance.implicitWidth) * expand + volumeGrowthX
    width: visible ? regularW + (Math.max(glance.implicitWidth, batteryLabel.implicitWidth + Style.space(20)) - regularW) * batteryMix : 0
    height: visible ? glance.implicitHeight + (fullH - glance.implicitHeight) * expand
      + volumeGrowthY : 0

    Loader {
      id: volumeControls
      anchors.fill: parent
      z: 2
      active: win.cornerVolumeOpen || lyricPill.volumeMix > 0
      enabled: win.cornerVolumeOpen && lyricPill.volumeMix > 0.8
      opacity: Math.min(1, Math.max(0, (lyricPill.volumeMix - 0.38) / 0.62))
      sourceComponent: CornerVolume {
        island: win.island
        vertical: lyricPill.down
        nearBottom: win.cornerBottom
        nearLeft: win.cornerLeft
        animate: win.morph
        onBack: win.cornerVolumeOpen = false
        onDraggingChanged: if (!dragging && !pillHover.hovered) holdTimer.restart()
      }
    }
    // The droplet's face leaves early and the pill's content arrives late, so
    // the two overlap while the shape is still moving.
    readonly property real faceOut: Math.min(1, Math.max(0, expand / 0.35))
    readonly property real contentDelay: 0.28
    readonly property real contentIn: Math.min(1, Math.max(0, (expand - contentDelay) / (1 - contentDelay)))
    Row {
      id: batteryLabel
      anchors.centerIn: parent
      spacing: Style.space(5)
      opacity: Math.min(1, Math.max(0, (lyricPill.batteryMix - 0.25) / 0.55))
      visible: opacity > 0
      Accessible.name: win.island.tr("batteryLow") + " " + batteryPercent.text
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "⚠"
        color: win.island.batteryLevel <= win.island.criticalBatteryPercent ? Commons.Color.urgent : Commons.Color.warning
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
      Text {
        id: batteryPercent
        anchors.verticalCenter: parent.verticalCenter
        text: Math.max(0, win.island.batteryLevel) + "%"
        color: palette.windowText
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.weight: Font.DemiBold
      }
    }
    // The resting droplet's face (smart, dashboard or rings).
    CornerGlance {
      id: glance
      anchors.centerIn: parent
      island: win.island
      look: win.island.cfg.cornerStyle
      cornerRight: !win.cornerLeft
      cornerBottom: win.cornerBottom
      faceFill: lyricPill.restSurface
      faceOutline: win.shellStroke
      faceLine: win.shellStrokeWidth
      anchors.horizontalCenterOffset: badgeFace && lyricPill.down
        ? (win.cornerLeft ? -1 : 1) * (lyricPill.width - implicitWidth) / 2 : 0
      focusFinishCheck: !win.island.cfg.ringActivity || (dockLens.visible && dockLens.finishCheck)
      timerShownInLens: dockLens.visible && dockLens.lensVisible
      anchors.verticalCenterOffset: lyricPill.down ? lyricPill.flip * (glance.implicitHeight / 2 - lyricPill.height / 2) : 0
      visible: win.droplet && opacity > 0
      opacity: win.droplet ? (1 - lyricPill.faceOut) * (1 - lyricPill.batteryMix) : 0
    }
    visible: statusLoader.detached && (shown || opacity > 0)
    enabled: shown && !win.lyricsPushExclusive
    readonly property real offset: body.width / 2 + win.ear + margin
    readonly property bool fitsLeft: win.bodyCenter - offset - width >= margin
    readonly property bool fitsRight: win.bodyCenter + offset + width <= win.width - margin
    readonly property bool leftSide: fitsLeft && (!fitsRight || win.island.cfg.lyricsSide === "left")
    readonly property bool stacked: !fitsLeft && !fitsRight
    readonly property real besideX: stacked ? (win.width - width) / 2
      : leftSide ? win.bodyCenter - offset * separation - width : win.bodyCenter + offset * separation
    // The corner pill's right edge lines up with the bar's (it sits Style.space(9) in from the screen edge, plus the bar border).
    readonly property var fixedRect: win.fixedCorner ? win.lyricsDropletBox(width, height) : null
    readonly property real cornerX: fixedRect ? fixedRect.x : win.width - win.cornerMarginX - width
    x: Math.round(besideX + (cornerX - besideX) * dock)
    readonly property real lyricHeight: win.peekView ? win.peekView.implicitHeight + 2 * Style.spacing.lg : height
    readonly property real depth: win.barSize + win.gap + (stacked ? lyricHeight + margin
      : Math.max(0, (lyricHeight - height) / 2))
    readonly property real homeY: win.edge === "bottom" ? win.height - depth - height : depth
    readonly property real cornerGap: Style.space(4) + Style.space(win.island.cfg.cornerMarginY ?? 0)
    readonly property real cornerY: fixedRect ? fixedRect.y
      : win.edge === "bottom" ? win.height - win.barSize - win.gap - cornerGap - height + win.cornerHatShift
        : win.barSize + win.gap + cornerGap + win.cornerHatShift
    y: Math.round(homeY + (cornerY - homeY) * dock)
    Behavior on y { enabled: lyricPill.shown && win.morph && !win.corner; NumberAnimation { duration: Style.duration(145); easing.type: Easing.OutCubic } }
    readonly property real listRadius: down ? Math.min(width, height) / 2 * (1 - expand)
      + Math.min(width / 2, Style.space(14)) * expand : Math.min(width, height) / 2
    radius: listRadius + (Math.min(width, height) / 2 - listRadius) * Math.max(volumeMix, batteryMix)
    clip: down || volumeMix > 0
    readonly property color restSurface: theme.pill
    readonly property real baseOpacity: Math.max(batteryMix, dockLens.engaged ? dockLens.panelMix
      : (win.droplet && glance.badgeFace) ? Math.min(1, Math.max(0, expand * 1.8)) : 1)
    readonly property real readability: theme.liquid ? Math.max(expand, batteryMix, volumeMix) : 0
    color: Qt.rgba(
      restSurface.r + (theme.panel.r - restSurface.r) * readability,
      restSurface.g + (theme.panel.g - restSurface.g) * readability,
      restSurface.b + (theme.panel.b - restSurface.b) * readability,
      (restSurface.a + (theme.panel.a - restSurface.a) * readability) * baseOpacity)
    border.color: Qt.rgba(win.shellStroke.r, win.shellStroke.g, win.shellStroke.b, win.shellStroke.a * baseOpacity)
    border.width: win.shellStrokeWidth
    Loader {
      anchors.fill: parent
      active: lyricPill.visible && theme.liquid && !theme.refractiveBackdrop && theme.rim > 0
      opacity: lyricPill.baseOpacity
      sourceComponent: GlassRim {
        radius: lyricPill.radius
        intensity: theme.rimReflection
        // The native border stays visible while moving. Only rebuild the
        // decorative gradient geometry for the final size.
        resizing: expandMotion.running || volumeMotion.running || batteryMotion.running
      }
    }
    transformOrigin: Item.Center
    opacity: shown ? 1 : 0
    scale: win.morph ? pop : 1
    Behavior on opacity {
      enabled: win.morph
      NumberAnimation {
        duration: win.interactionTime(lyricPill.shown ? 145 : 110)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
      }
    }

  }

  Item {
    id: body

    // Keyboard navigation starts here: Tab walks the controls from it, and
    // Esc (from any control that doesn't use it) closes the island.
    readonly property bool navigable: win.expanded && win.island.pinned && win.island.keyboardNav
    readonly property bool windowActive: Window.active
    function home() {
      if (!navigable || win.island.keyboardMode) return
      var f = Window.activeFocusItem
      if (!f || f === Window.contentItem || !f.visible) forceActiveFocus()
    }
    onWindowActiveChanged: if (windowActive) home()
    Connections {
      target: win.island
      function onKeyboardHome() { Qt.callLater(body.home) }
    }
    Keys.onEscapePressed: {
      win.island.pinned = false
      win.endHover()
    }

    // Exact critically damped spring, sampled once per rendered frame.
    // Retargeting changes only the destination. Position and velocity survive
    // reversals, including when delayed page content changes the height.
    component Axis: QtObject {
      required property real goal
      property real position: 0
      property real velocity: 0
      readonly property bool moving: position !== goal || velocity !== 0
      function settle() { velocity = 0; position = goal }
      function step(dt, rate, distanceLimit, speedLimit) {
        if (!moving) return
        const error = position - goal
        const decay = Math.exp(-rate * dt)
        const impulse = (velocity + rate * error) * dt
        const offset = (error + impulse) * decay
        const nextSpeed = (velocity - rate * impulse) * decay
        if (Math.abs(offset) < distanceLimit && Math.abs(nextSpeed) < speedLimit) {
          settle()
          return
        }
        velocity = nextSpeed
        position = goal + offset
      }
    }
    function seedFromCorner(box) {
      horizontal.position = box.width
      horizontal.velocity = 0
      heightAxis.position = box.height
      heightAxis.velocity = 0
    }
    Axis { id: horizontal; goal: win.targetWidth }
    Axis { id: heightAxis; goal: win.targetHeight }
    readonly property bool closing: win.mode === "closed"
    readonly property bool osdMotion: win.mode === "peek" && win.island.peekReason === "osd"
    // Keep each surface on one short, non-bouncy curve. The lyrics card
    // opens in place; the clock grows from its edge and returns to it.
    readonly property real rate: (win.cornerReturning ? 37 : win.cornerBody && !closing ? 34
      : osdMotion ? 43 : win.lyricsBody ? 39 : win.mode === "peek" ? 46 : closing ? 42 : 35) * (win.soft ? 0.9 : 1)
    // Sub-pixel spring tails can keep the full-screen lens map busy even
    // after movement is no longer visible. Give the native glass a shorter
    // critically damped transition and stop just under one logical pixel.
    readonly property bool nativeLens: theme.refractiveBackdrop
    readonly property real motionRate: rate * (nativeLens ? 1.45 : 1)
    readonly property real distanceLimit: nativeLens ? 0.85 : 0.35
    readonly property real speedLimit: nativeLens ? 46 : 12
    readonly property real reveal: win.targetHeight > 0
      ? Math.max(0, Math.min(1, height / win.targetHeight)) : 1
    readonly property bool resizing: animated && (horizontal.moving || heightAxis.moving)
    readonly property bool animated: win.morph
    onResizingChanged: if (!resizing && win.mode === "closed") {
      win.cornerPanelSeed = null
      win.lyricsOrigin = false
    }
    onAnimatedChanged: if (horizontal && heightAxis) { horizontal.settle(); heightAxis.settle() }
    Component.onCompleted: { horizontal.settle(); heightAxis.settle() }
    FrameAnimation {
      running: body.resizing
      onTriggered: {
        const dt = Math.min(0.08, frameTime > 0 ? frameTime : 1 / 120)
        horizontal.step(dt, body.motionRate * 1.08, body.distanceLimit, body.speedLimit)
        heightAxis.step(dt, body.motionRate, body.distanceLimit, body.speedLimit)
      }
    }
    // Keep pointer regions pixel-aligned, but do not round the moving edges.
    width: Math.max(0, animated ? horizontal.position : win.targetWidth)
    height: Math.max(0, animated ? heightAxis.position : win.targetHeight)
    readonly property real along: win.bodyVertical ? height : width
    readonly property real across: win.bodyVertical ? width : height
    readonly property real inset: win.barSize + win.gap
    readonly property var fixedRect: win.lyricsBody ? win.lyricsBox(width, height)
      : win.cornerBody ? win.cornerPanelBox(width, height) : null
    x: fixedRect ? fixedRect.x : !win.vertical ? win.bodyCenter - width / 2 : win.edge === "right" ? win.width - inset - width : inset
    y: fixedRect ? fixedRect.y : win.vertical ? win.bodyCenter - height / 2 : win.edge === "bottom" ? win.height - inset - height : inset

    Rectangle {
      anchors.fill: parent
      visible: (win.lyricsBody || win.cornerBody || win.island.cfg.floating) && !win.cornerGlanceShown
      radius: Math.min(width / 2, height / 2, win.radius)
      color: win.surface
      border.color: win.shellStroke
      border.width: win.shellStrokeWidth
      Loader {
        anchors.fill: parent
        active: parent.visible && theme.liquid && !theme.refractiveBackdrop && theme.rim > 0
        sourceComponent: GlassRim {
          radius: Math.min(width / 2, height / 2, win.radius)
          intensity: theme.rimReflection
          resizing: body.resizing
        }
      }
    }

    IslandShape {
      visible: !win.lyricsBody && !win.cornerBody && !win.island.cfg.floating && bodyWidth > 0.5 && bodyHeight > 0.5
      edge: win.edge
      // A spring can dip just below zero while closing.
      bodyWidth: body.along
      bodyHeight: body.across
      radius: win.radius
      ear: win.ear
      fillColor: win.compact ? win.surface : theme.edge
      fillColorEnd: win.surface
      fadeLength: Math.max(win.barSize, Style.space(26))
      strokeColor: win.shellStroke
      strokeWidth: win.shellStrokeWidth
    }

    LiquidLens {
      id: clockFace
      anchors.fill: parent
      visible: win.cornerGlanceShown
      island: win.island
      surface: win.surface
      outline: win.shellStroke
      outlineWidth: win.shellStrokeWidth
      liquid: Commons.Color.accent
      countColor: palette.windowText
    }

    Item {
      id: content

      Loader {
        id: statusLoader
        // Never move a fading satellite into the middle of an incoming alert.
        readonly property bool detached: win.lyricStrip || win.cornerShow || (!win.compact && lyricPill.opacity > 0)
        parent: detached ? lyricPill : content
        active: win.hasStrip
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: detached
          ? IslandGeometry.cornerMorphOffset(lyricPill.volumeGrowthX, !win.cornerLeft) : 0
        anchors.verticalCenterOffset: detached
          ? IslandGeometry.cornerMorphOffset(lyricPill.volumeGrowthY, win.cornerBottom) : 0
        // The controls take over the same surface, not a second row under its face.
        readonly property bool resting: win.compact || win.lyricStrip || win.cornerShow
        enabled: resting && lyricPill.expand > 0.85 && !win.cornerVolumeOpen
        opacity: resting ? (win.droplet ? lyricPill.contentIn * (1 - lyricPill.batteryMix) : 1)
          * (1 - Math.min(1, lyricPill.volumeMix / 0.64)) : 0
        visible: opacity > 0
        Behavior on opacity {
          // Every corner morph drives its own fade. Only the standalone strip
          // uses a separate opacity transition.
          enabled: win.morph && !win.droplet && lyricPill.volumeMix === 0 && !win.cornerVolumeOpen
          NumberAnimation { duration: Style.duration(statusLoader.resting ? 135 : 65); easing.type: Easing.OutCubic }
        }
        HoverHandler { id: stripHover }
        sourceComponent: StatusStrip {
          consuming: win.compactEligible || (statusLoader.resting && statusLoader.visible && statusLoader.opacity > 0)
          nearby: stripHover.hovered
          screenName: win.screenName
          onChosen: enterTimer.stop()
          onVolumeRequested: {
            if (win.cornerShow && win.island.levels.volume >= 0) {
              holdTimer.stop()
              lyricPill.hoverHold = true
              win.cornerVolumeOpen = true
            }
          }
          onNetworkRequested: {
            holdTimer.stop()
            lyricPill.hoverHold = false
            win.cornerVolumeOpen = false
          }
          island: win.island
          resting: win.mode === "closed" || win.lyricStrip
          // Keep the hovered strip's geometry stable while transient peeks hide it.
          vertical: win.droplet && win.island.cfg.cornerExpand === "list"
          droplet: win.droplet
        }
      }

      anchors.fill: parent
      clip: true

      // The content keeps its final size and stays pinned to the bar side,
      // so it is uncovered from the bar outwards as the body grows.
      Item {
        id: inner
        width: Math.max(body.width, win.targetWidth)
        height: Math.max(body.height, win.targetHeight)
        x: (win.cornerBody ? !win.cornerLeft : win.edge === "right") ? body.width - width : 0
        y: win.bodyBottom ? body.height - height : 0

        Loader {
          id: peekLoader
          active: win.keepPeek
          sourceComponent: Component {
            PeekView {
              id: peekItem
              screenName: win.screenName
              lyricsMaxLines: win.pushLyrics ? 2 : 0
              availableWidth: win.openWidth - 2 * Style.spacing.xxl
              island: win.island
              x: (body.width - width) / 2 - inner.x
              y: win.bodyBottom ? inner.height - height - Style.spacing.lg : Style.spacing.lg
              width: implicitWidth
              enabled: shown
              // One reversible transition for the entire glance.
              readonly property bool shown: win.mode === "peek"
              property real presence: shown ? 1 : 0
              Behavior on presence {
                enabled: win.island.animate
                NumberAnimation {
                  duration: Style.duration(body.nativeLens ? (peekItem.shown ? 105 : 65) : (peekItem.shown ? 145 : 85))
                  easing.type: Easing.Bezier
                  easing.bezierCurve: Style.easeOut
                }
              }
              opacity: presence
              visible: presence > 0 && !(peekItem.reason === "notification" && !note)
              transformOrigin: (win.cornerBody || (win.lyricsSurface && win.corner))
                ? (win.cornerLeft ? (win.bodyBottom ? Item.BottomLeft : Item.TopLeft)
                  : (win.bodyBottom ? Item.BottomRight : Item.TopRight))
                : win.bodyBottom ? Item.Bottom : (win.edge === "left" ? Item.Left
                  : (win.edge === "right" ? Item.Right : Item.Top))
              scale: !win.morph || body.osdMotion ? 1 : 0.97 + 0.03 * presence
            }
          }
        }

        Loader {
          id: lyricsPlayerLoader
          active: win.keepLyricsPlayer
          sourceComponent: MediaCard {
            id: lyricsPlayer
            island: win.island
            hoverPlayer: true
            inlineLyrics: false
            readonly property bool shown: win.lyricsPlayerVisible
            enabled: shown
            // Do not reflow metadata, album art, or transport during the
            // reveal. Only the parent mask changes size.
            width: Math.max(0, win.playerWidth - 2 * win.lyricsPad)
            x: (body.width - width) / 2 - inner.x
            y: win.bodyBottom ? inner.height - height - win.lyricsPad : win.lyricsPad
            property real presence: shown ? 1 : 0
            Behavior on presence {
              enabled: win.morph
              NumberAnimation { duration: Style.duration(body.nativeLens ? (lyricsPlayer.shown ? 100 : 70) : (lyricsPlayer.shown ? 125 : 100)); easing.type: Easing.OutCubic }
            }
            opacity: presence * (shown && win.morph ? Math.min(1, body.reveal * 1.65) : 1)
            visible: presence > 0
          }
        }

        Loader {
          id: openLoader
          active: win.keepOpen || (win.expanded && !win.lyricsExpanded)
          asynchronous: win.mode !== "open" || win.lyricsExpanded
          sourceComponent: Component {
            OpenView {
              id: openItem
              island: win.island
              x: (body.width - width) / 2 - inner.x
              enabled: shown
              y: win.bodyBottom ? inner.height - implicitHeight - win.pad : win.pad
              width: Math.max(0, win.openWidth - 2 * win.pad)
              maxHeight: Math.max(0, win.bodyHeightLimit - 2 * win.pad)
              shown: win.mode === "open" && !win.lyricsExpanded
              property real presence: shown ? 1 : 0
              Behavior on presence {
                enabled: win.morph
                NumberAnimation { duration: Style.duration(body.nativeLens ? (openItem.shown ? 105 : 70) : (openItem.shown ? 135 : 100)); easing.type: Easing.OutCubic }
              }
              opacity: presence * (shown && win.morph && !win.cornerBody ? Math.min(1, body.reveal * 1.55) : 1)
              visible: presence > 0
            }
          }
        }
      }
    }
  }
}
