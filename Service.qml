import QtQuick
import qs.Commons
import qs.Commons as IslandCommons
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "IslandModel.js" as IslandModel
import "IslandGeometry.js" as IslandGeometry
import "IslandSettings.js" as IslandSettings
import "AgendaModel.js" as AgendaModel
import "IcsModel.js" as IcsModel
import "NotificationModel.js" as NM
import "PrivacyModel.js" as PrivacyModel
import "AgentModel.js" as AgentModel
import "IslandIdle.js" as IslandIdle
import "IslandIcons.js" as IslandIcons
import "NotificationSecurity.js" as NotificationSecurity
import "CuePolicy.js" as CuePolicy
import "FocusMotion.js" as FocusMotion
import "FocusModel.js" as FocusModel
import "UsbStorageModel.js" as UsbStorageModel

// Headless owner of the island state. One IslandWindow is mounted per screen;
// they all read media and timer state from here, so two monitors never show
// two different songs or two diverging timers.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // "peek" is the short glance after something changes (new song, timer
  // done); "pinned" keeps the island open until toggled again (IPC or a
  // click on the clock).
  property alias pinned: ownership.pinned
  readonly property alias panelScreen: ownership.owner
  PanelOwnership {
    id: ownership
    targets: root.monitorTargets
    focused: Hyprland.focusedMonitor?.name ?? ""
  }
  function hoverPanel(screen, initialPage) {
    if (!ownership.canHover(screen, wantsKeyboard)) return false
    if (initialPage) showPage(initialPage)
    return ownership.enterHover(screen, wantsKeyboard)
  }
  function leavePanel(screen) { ownership.leaveHover(screen) }
  signal panelCloseRequested()
  signal cornerPanelRequested(string screen)
  function closePanel() {
    panelCloseRequested()
    ownership.close()
    dismissPeek()
  }
  function togglePanelFrom(screen) {
    if (pinned && (!monitorTargets.includes(screen) || panelScreen === screen)) pinned = false
    else {
      openAnchor = "clock"
      ownership.pinAt(screen)
    }
  }
  property var cueState: CuePolicy.empty()
  readonly property var activeCue: cueState.active
  readonly property bool peeking: activeCue?.channel === "peek"
  readonly property string peekReason: activeCue?.channel === "peek" ? activeCue.reason : ""
  // The face and notification service also inspect a high-priority peek.
  readonly property string centerCueKind: activeCue?.kind ?? ""
  readonly property bool centerActive: activeCue?.channel === "center"
  readonly property string usbCapacity: activeCue?.channel === "center" && activeCue.kind === "usbAdded"
    ? activeCue.payload?.capacity ?? "" : ""
  onActiveCueChanged: armCueTimer()
  UsbStorage {
    watching: root.cfg.cornerMode && root.cfg.statusStrip && root.cfg.cornerDroplet
    watchVideo: root.cfg.privacyDots
    onVideoTopologyChanged: privacyLoader.item?.refreshCameraPresence()
    onCue: (kind, bytes) => {
      if (root.isOpen) return
      var capacity = kind === "usbAdded" ? UsbStorageModel.capacity(bytes) : ""
      root.showCenterCue(kind, capacity ? 1900 : kind.endsWith("Added") ? 850 : 550, "", { capacity: capacity })
    }
  }


  // ------------------------------------------------------------- settings

  // Omarchy doesn't hand settings to service plugins, so read our own entry
  // from shell.json: { "id": "simayon.notch", "language": "es" }. It
  // lives under "plugins", or in the bar layout once the island is put on the
  // bar to hide Omarchy's indicators.
  property var settings: ({})
  // The same entry with every key validated and defaulted (IslandSettings).
  readonly property var cfg: IslandSettings.normalize(settings)
  // Whether shell.json holds an entry for the island at all; without one
  // there is nowhere to save settings to.
  property bool hasEntry: false
  readonly property var barSections: ["left", "centerBegin", "center", "centerEnd", "right", "tray"]
  // Ids of every widget on the bar, to know whether Omarchy's clock,
  // elsewhen or weather are there before handing a click to them.
  property var onBar: []
  property var elsewhenEntry: null
  property string jsonPosition: "top"
  function isOnBar(id) { return onBar.indexOf(id) !== -1 }

  readonly property string lang: IslandModel.language(cfg.language || Quickshell.env("LANG"))
  readonly property var locale: Qt.locale(lang === "pt" ? "pt_BR" : (lang === "es" ? "es_ES" : "en_US"))
  // The island sits over the bar's clock by default: hovering it opens the
  // island and a left click pins it, instead of Omarchy's calendar popup.
  readonly property bool overClock: cfg.clock
  // Where Omarchy's quick toggles live: "island" (here, and the bar only
  // shows the ones that are on), "both", or "bar" (Omarchy's own, untouched).
  readonly property string togglesMode: cfg.toggles
  readonly property bool imperial: cfg.units === "imperial"
  // Take over Omarchy's OSD (volume, brightness, mic...). Off by default:
  // only one plugin can own the "osd" IPC target, so Omarchy's has to be
  // disabled first (omarchy plugin disable omarchy.osd).
  readonly property bool osdEnabled: cfg.osd
  property bool omarchyOsdDisabled: false
  readonly property bool osdLive: osdEnabled && omarchyOsdDisabled
  readonly property bool batteryEnabled: cfg.battery
  // Click the date to pin Island, open a page or forward to the native clock.
  readonly property string clockClick: cfg.clockClick
  // What the island hangs from: Omarchy's "clock", its own bar "widget", or
  // the "center" of the bar.
  readonly property string anchorMode: cfg.anchor
  readonly property int openWidth: cfg.openWidth
  readonly property int clockWidth: cfg.clockWidth
  readonly property bool hoverOpen: cfg.hoverOpen
  readonly property int hoverDelay: cfg.hoverDelay
  readonly property int peekDuration: cfg.peekDuration
  readonly property string defaultPage: cfg.defaultPage
  // Motion everywhere in the island; off gives instant changes.
  readonly property bool animate: cfg.animations && !Style.reduceMotion
  // A text field in the island is being edited: the island takes the
  // keyboard and stays open until it's done.
  property bool wantsKeyboard: false
  onWantsKeyboardChanged: if (!wantsKeyboard && keyboardMode) stopKeyboard(false)

  // ------------------------------------------------------------- keyboard navigation

  // A pinned island can be walked with Tab (setting "keyboard"): it takes
  // the keyboard when clicked, never on hover. `island keyboard` pins it
  // and takes the keyboard straight away (keyboardGrab) until Esc or close.
  readonly property bool keyboardNav: cfg.keyboard
  property bool keyboardGrab: false
  onPinnedChanged: if (!pinned) keyboardGrab = false
  // A text field let go of the keyboard: navigation goes on from the island.
  signal keyboardHome()
  function grabKeyboard() {
    if (!keyboardNav) return false
    pinned = true
    keyboardGrab = true
    keyboardHome()
    return true
  }

  // ------------------------------------------------------------- keyboard mode

  // Omarchy's `notifications keyboard`: the island opens on its
  // notifications and takes the keyboard to walk them, until Esc, a while
  // without keys, or the island closing. keyboardOrder is the page's cards
  // top to bottom (set by the page).
  property bool keyboardMode: false
  property string keyboardKey: ""
  property var keyboardOrder: []
  property var keyboardOrderBefore: []
  onKeyboardOrderChanged: {
    if (keyboardMode) keyboardKey = NM.keepSelection(keyboardOrderBefore, keyboardOrder, keyboardKey)
    keyboardOrderBefore = keyboardOrder
  }
  Timer {
    id: keyboardIdle
    interval: root.cfg.notifyKeyboardIdle
    onTriggered: root.stopKeyboard(true)
  }
  function startKeyboard() {
    if (captureDemo || !notify || notify.rows.length === 0) return false
    if (notify.liveRows.length === 0) notificationHistoryView = true
    else if (notify.historyRows.length === 0) notificationHistoryView = false
    showPage("notifications")
    pinned = true
    keyboardMode = true
    wantsKeyboard = true
    if (keyboardOrder.indexOf(keyboardKey) < 0) keyboardKey = keyboardOrder.length > 0 ? keyboardOrder[0] : ""
    keyboardIdle.restart()
    return true
  }
  function stopKeyboard(close) {
    keyboardIdle.stop()
    keyboardMode = false
    keyboardKey = ""
    if (wantsKeyboard) wantsKeyboard = false
    if (close) pinned = false
  }
  // A key from the island's window, by name (see NM.keyCommand).
  function keyboardPress(name) {
    if (!keyboardMode) return false
    var c = NM.keyCommand(name)
    if (!c) return false
    keyboardIdle.restart()
    if (c.command === "exit") { stopKeyboard(true); return true }
    if (c.command === "prev" || c.command === "next") {
      keyboardKey = NM.stepKey(keyboardOrder, keyboardKey, c.command === "next" ? 1 : -1)
      return true
    }
    var key = keyboardKey
    var row = key && notify ? notify.rowFor(key) : null
    if (!row) return true
    if (c.command === "activate") notify.activate(key)
    else if (c.command === "dismiss") {
      // A live one moves to Earlier: go on to its neighbour either way.
      var next = NM.stepKey(keyboardOrder, key, 1)
      if (next === key) next = NM.stepKey(keyboardOrder, key, -1)
      if (notify.dismiss(key) && next !== key) keyboardKey = next
    } else if (c.command === "copy") {
      if (row.codes && row.codes.length > 0) notify.copyCode(key, row.codes[0])
    } else if (c.command === "action") {
      if (row.live && c.n <= row.actions.length && notify.invoke(key, row.actions[c.n - 1].id)) stopKeyboard(true)
    }
    return true
  }

  // ------------------------------------------------------------- saving

  readonly property string pluginId: "simayon.notch"

  // Through the host's own entry writer (the same one Omarchy's clock uses
  // when cycling formats), applied locally first so the page reacts on the
  // click; the shell.json watcher closes the loop. Without that API, the
  // CLI writes one key at a time.
  // Settings that can hold a private link are never put on a command line
  // (anyone on the machine can read arguments); without the inline writer
  // they are not saved from here, and the page says how to set them.
  readonly property var privateKeys: ["icsSources"]
  property bool privateBlocked: false
  property bool settingsWriteFailed: false
  function saveSetting(key, value) {
    var spec = IslandSettings.spec(key)
    if (!spec) return false
    var entry = IslandSettings.withValue(settings, key, value, pluginId)
    if (JSON.stringify(settings) === JSON.stringify(entry)) return true
    if (caps.persist) {
      privateBlocked = false
      settingsWriteFailed = !writeEntry(entry)
      return !settingsWriteFailed
    }
    if (privateKeys.indexOf(key) >= 0) {
      privateBlocked = true
      return false
    }
    var stored = entry[key] === undefined ? spec.def : entry[key]
    var accepted = runThen(["omarchy", "bar", "set", pluginId, key, JSON.stringify(stored), "--json"], function(ok) {
      root.settingsWriteFailed = !ok
      if (ok) root.settings = IslandSettings.withValue(root.settings, key, value, root.pluginId)
    })
    if (!accepted) settingsWriteFailed = true
    return accepted
  }
  function setMotionMode(mode) {
    if (!canApplyLayout) return false
    var entry = IslandSettings.withMotion(settings, mode, pluginId)
    if (!entry) return false
    settingsWriteFailed = !writeEntry(entry)
    return !settingsWriteFailed
  }
  property var layoutUndo: null
  readonly property bool canApplyLayout: caps.persist && hasEntry
  function chooseLayout(mode) {
    if (!canApplyLayout) return false
    var previous = settings
    var update = IslandSettings.applyLayout(previous, mode, pluginId)
    if (!update) return false
    if (JSON.stringify(previous) === JSON.stringify(update.entry)) return true
    if (!writeEntry(update.entry)) { settings = previous; return false }
    layoutUndo = update.undo
    return true
  }
  function undoLastLayout() {
    if (!canApplyLayout || !layoutUndo) return false
    var previous = settings
    var restored = IslandSettings.undoLayout(previous, layoutUndo, pluginId)
    if (JSON.stringify(previous) !== JSON.stringify(restored) && !writeEntry(restored)) {
      settings = previous
      return false
    }
    layoutUndo = null
    return true
  }
  readonly property var monitorNames: Array.from(Quickshell.screens, function(s) { return String(s.name) }).sort()
  readonly property var monitorTargets: IslandSettings.monitorTargets(monitorNames, cfg.monitor)
  readonly property var notchScreens: Array.from(Quickshell.screens).filter(function(s) {
    return root.monitorTargets.indexOf(String(s.name)) !== -1
  })
  // Back to defaults; the OSD and the notifications are Omarchy's by
  // default, so give back whichever the island had.
  function resetSettings() {
    if (takeoverBusy()) return
    var previous = settings
    var defaults = IslandSettings.withoutOwnKeys(previous, pluginId)
    if (JSON.stringify(previous) === JSON.stringify(defaults)) return
    var hadOsd = osdEnabled
    var hadNotifications = notificationsEnabled
    if (!writeEntry(defaults)) { settings = previous; return }
    var giveBack = []
    if (hadOsd) giveBack.push("osd")
    if (hadNotifications) giveBack.push("notifications")
    function next() {
      if (giveBack.length > 0) root.restoreStock(giveBack.shift(), next)
    }
    if (giveBack.length > 0) settleThen(next)
  }
  function writeEntry(entry) {
    if (!caps.persist) return false
    try {
      if (!shell.updateEntryInline(pluginId, entry)) return false
      settings = entry
      return true
    } catch (e) {
      console.warn("island: could not save settings:", e)
      return false
    }
  }

  // Serialize host commands and shell.json settling; failed commands may
  // have partially applied, so the handoff also gets a failure continuation.
  property var _afterCommand: null
  property string takeoverError: ""
  Process {
    id: commandRunner
    onExited: (code, status) => root.commandFinished(code === 0 && Number(status) === 0)
  }
  function commandFinished(ok) {
    var next = _afterCommand
    _afterCommand = null
    if (next) settleThen(function() { next(ok) })
  }
  function takeoverBusy() { return commandRunner.running || settle.running }
  function runThen(command, next) {
    if (takeoverBusy()) return false
    _afterCommand = next || null
    commandRunner.command = ["timeout", "--kill-after=2s", "10s"].concat(command)
    commandRunner.running = true
    return true
  }
  function takeoverProblem(key, stage) {
    takeoverError = key
    console.warn("island: " + key + " handoff could not " + stage)
  }
  function saveTakeoverSetting(key, value, done) {
    if (cfg[key] === value) { done(true); return }
    var previous = settings
    var entry = IslandSettings.withValue(previous, key, value, pluginId)
    if (caps.persist) {
      var saved = writeEntry(entry)
      if (!saved) settings = previous
      settleThen(function() { done(saved) })
      return
    }
    var stored = entry[key] === undefined ? IslandSettings.spec(key).def : entry[key]
    runThen(["omarchy", "bar", "set", pluginId, key, JSON.stringify(stored), "--json"], function(ok) {
      if (ok) root.settings = entry
      done(ok)
    })
  }
  function restoreStock(key, done, retried) {
    runThen(["omarchy", "plugin", "enable", "omarchy." + key], function(ok) {
      if (!ok && !retried) { root.restoreStock(key, done, true); return }
      if (!ok) root.takeoverProblem(key, "restore Omarchy's plugin")
      if (ok) root.writeMarker(key, false, function() { if (done) done(true) })
      else if (done) done(false)
    })
  }
  function setTakeover(key, on) {
    if (takeoverBusy()) return false
    takeoverError = ""
    var notification = key === "notifications"
    var value = notification ? (on ? "island" : "off") : on
    if (!on) {
      saveTakeoverSetting(key, value, function(saved) {
        if (!saved) root.takeoverProblem(key, "save the handback setting")
        // A failed notification probe cannot serve anyone; recover stock
        // even if the Notch preference cannot be saved off.
        if (saved || (notification && root.notifyFailed)) root.restoreStock(key)
      })
      return true
    }
    if (notification) {
      if (notificationsLive) return true
      notifyFailed = false
      _probeTries = 0
    } else if (osdLive) return true
    function disableStock() {
      root.runThen(["omarchy", "plugin", "disable", "omarchy." + key], function(ok) {
        if (!ok) {
          root.takeoverProblem(key, "disable Omarchy's plugin")
          root.restoreStock(key)
          return
        }
        root.saveTakeoverSetting(key, value, function(saved) {
          if (!saved) {
            root.takeoverProblem(key, "save the takeover setting")
            root.restoreStock(key)
          }
        })
      })
    }
    // Record a recovery hint before stopping either stock plugin.
    writeMarker(key, true, function(ok) {
      if (ok) disableStock()
      else root.takeoverProblem(key, "record a recovery marker")
    })
    return true
  }
  function setOsd(on) { return setTakeover("osd", on) }
  function setNotifications(mode) { return setTakeover("notifications", mode === "island") }
  function placeByClock() {
    runThen(["omarchy", "bar", isOnBar(pluginId) ? "move" : "put", pluginId, "--after", "omarchy.clock"])
  }
  function openConfig() {
    runAction(["sh", "-c", 'command -v omarchy-launch-config-editor >/dev/null && exec omarchy-launch-config-editor "$1" || exec xdg-open "$1"',
      "sh", Quickshell.env("HOME") + "/.config/omarchy/shell.json"])
  }
  // shell.json is re-read after each write; give that a moment before the
  // next writer goes.
  Timer {
    id: settle
    interval: 600
    property var next: null
    onTriggered: {
      var fn = next
      next = null
      if (fn) fn()
    }
  }
  function settleThen(fn) { settle.next = fn; settle.restart() }

  // Tested against Omarchy 4.x; another major gets a quiet note in Settings.
  property string omarchyVersion: ""
  readonly property bool omarchyTested: omarchyVersion === "" || /^4\./.test(omarchyVersion)
  FileView {
    path: "/usr/share/omarchy/version"
    printErrors: false
    onLoaded: root.omarchyVersion = text().trim()
  }
  // The island's own version, from its manifest, for the credit line.
  property string version: ""
  FileView {
    path: String(Qt.resolvedUrl("manifest.json")).replace(/^file:\/\//, "")
    printErrors: false
    onLoaded: { try { root.version = String(JSON.parse(text()).version || "") } catch (e) { } }
  }

  // The bar's look in shell.json: "opaque", "glassy" or "none". A glassy bar
  // is see-through with Hyprland blurring what is behind it, so the island
  // copies that (same tint, and its own blur rule) to look like the same
  // surface instead of an opaque patch hanging from a frosted bar.
  property string barLook: "opaque"
  property bool floatingIslands: false
  readonly property bool glassy: barLook === "glassy"

  // Refraction, when available, is compositor-side and restricted to Notch.
  // Do not install plugins or override the compositor's global blur variant.
  readonly property bool wantsLiquid: cfg.statusSurface === "liquid-glass"
  readonly property bool wantsBlur: cfg.blur && (wantsLiquid || cfg.statusSurface === "glass"
    || (cfg.statusSurface === "bar" && glassy))
  property bool liquidBackend: false
  property bool liquidBackendChecked: false
  readonly property bool liquidBackendChecking: liquidProbe.running
  readonly property bool wantsRefraction: wantsLiquid && cfg.liquidRefraction === true
  readonly property bool refractionActive: wantsRefraction && liquidBackend && materialRun.refractionApplied
  property bool _materialApplied: false
  property string _lastMaterialRule: ""
  function syncBlur() { applyMaterial(false) }
  function applyMaterial(fallback) {
    if (materialRun.running) { materialRun.queued = true; return }
    if (!wantsBlur && !_materialApplied && !liquidBackend) return
    _materialApplied = wantsBlur || liquidBackend
    const refract = !fallback && wantsRefraction && liquidBackend
    // Hyprliquid needs the sharp compositor backdrop to make the lens
    // visible. The regular blur is the fallback, not another glass layer.
    const rounded = Math.max(18, Math.min(32, Math.round(Style.cornerRadius || 0)))
    const n = wantsLiquid || cfg.statusSurface === "glass" ? 0 : 0.3
    const material = refract ? ', ["hyprliquid:effect"] = "liquid_glass", ["hyprliquid:corner_radius"] = ' + rounded + ', ["hyprliquid:z_radius"] = ' + rounded
        + ', ["hyprliquid:glass_ior"] = 1.10, ["hyprliquid:glass_thickness"] = 420.0'
        + ', ["hyprliquid:highlight_style"] = ' + (nativeRim ? 4 : 0) + ', ["hyprliquid:vdf_map_mode"] = 1'
        + ', ["hyprliquid:vdf_map_update_policy"] = "onchange"' : ''
    const command = 'local replacement = assert(hl.layer_rule({ match = { namespace = "^omarchy-island$" }, blur = '
      + (wantsBlur && !refract ? "true" : "false") + ', ignore_alpha = ' + n + material + ' })); '
      + 'if _G.notchLayerMaterial then pcall(function() _G.notchLayerMaterial:set_enabled(false) end) end; '
      + '_G.notchLayerMaterial = replacement'
    if (_lastMaterialRule === command) return
    materialRun.refractiveRule = refract
    materialRun.command = ["hyprctl", "eval", command]
    materialRun.running = true
  }
  function scheduleMaterial() { Qt.callLater(syncBlur) }
  readonly property bool nativeRim: Number(cfg.liquidRim ?? 65) > 0
  onNativeRimChanged: if (refractionActive) scheduleMaterial()
  function probeLiquidBackend() { if (wantsLiquid) liquidProbe.running = true }
  onWantsLiquidChanged: { scheduleMaterial(); if (!liquidBackendChecked) probeLiquidBackend() }
  onWantsBlurChanged: scheduleMaterial()
  onWantsRefractionChanged: { scheduleMaterial(); if (wantsRefraction && !liquidBackend) probeLiquidBackend() }
  Process {
    id: materialRun
    property bool queued: false
    property bool refractiveRule: false
    property bool refractionApplied: false
    stdout: StdioCollector { id: materialOutput; waitForEnd: true }
    onExited: code => {
      const again = queued
      queued = false
      if (code === 0 && materialOutput.text.trim() === "ok") {
        root._lastMaterialRule = command[2]
        refractionApplied = refractiveRule
      } else if (refractiveRule) {
        refractionApplied = false
        Qt.callLater(root.applyMaterial, true)
        return
      }
      if (again) root.scheduleMaterial()
    }
  }
  Process {
    id: liquidProbe
    command: ["hyprctl", "-j", "plugin", "list"]
    stdout: StdioCollector { id: liquidPlugins; waitForEnd: true }
    onExited: code => {
      try {
        root.liquidBackend = code === 0 && JSON.parse(liquidPlugins.text)
          .some(plugin => String(plugin.name).toLowerCase() === "hyprliquid")
      } catch (_) { root.liquidBackend = false }
      root.liquidBackendChecked = true
      root.scheduleMaterial()
    }
  }
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "configreloaded") {
        root._lastMaterialRule = ""
        root.scheduleMaterial()
        root.probeLiquidBackend()
      }
    }
  }

  function tr(key, arg) { return IslandModel.t(lang, key, arg) }

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var config = JSON.parse(text())
        var layout = config.bar && config.bar.layout ? config.bar.layout : {}
        // Every section the bar draws, the same list as Omarchy's
        // Util.barSections, plus the "plugins" list for a service-only entry.
        var entries = (config.plugins || []).slice()
        var placed = []
        for (var s = 0; s < root.barSections.length; s++) {
          var list = Array.isArray(layout[root.barSections[s]]) ? layout[root.barSections[s]] : []
          entries = entries.concat(list)
          for (var j = 0; j < list.length; j++) if (list[j] && list[j].id) placed.push(String(list[j].id))
        }
        var mine = ({})
        var elsewhen = null
        for (var i = 0; i < entries.length; i++) {
          if (!entries[i]) continue
          if (entries[i].id === "simayon.notch") mine = entries[i]
          else if (entries[i].id === "omarchy.elsewhen") elsewhen = entries[i]
        }
        // A disabled plugin's entry can stay in the layout; it's not on the
        // bar for anything the island links to.
        var disabled = Array.isArray(config.disabledPlugins) ? config.disabledPlugins.map(String) : []
        placed = placed.filter(function(id) { return disabled.indexOf(id) === -1 })
        if (elsewhen && disabled.indexOf("omarchy.elsewhen") !== -1) elsewhen = null
        root.settings = mine
        root.hasEntry = !!mine.id
        root.omarchyNotificationsDisabled = disabled.indexOf("omarchy.notifications") !== -1
        root.omarchyOsdDisabled = disabled.indexOf("omarchy.osd") !== -1
        if (!root._configRead) {
          root._configRead = true
          notificationMarkerCheck.running = true
          osdMarkerCheck.running = true
        }
        root.onBar = placed
        root.elsewhenEntry = elsewhen
        var bar = config.bar || {}
        root.floatingIslands = bar.id === "lobo.islands"
        root.barLook = bar.background || (bar.transparent === true ? "none" : "opaque")
        root.jsonPosition = String(bar.position || "top")
      } catch (e) {
        console.warn("island: could not read shell.json:", e)
      }
    }
  }

  // ------------------------------------------------------------- bar & anchors

  // What the host offers, checked once instead of assumed: an Omarchy update
  // that drops or renames one of these degrades that one feature only.
  readonly property var caps: ({
    barState: !!(shell && shell.bar && "position" in shell.bar),
    persist: !!(shell && typeof shell.updateEntryInline === "function")
  })

  // Which edge the bar is on, live from the host, or from shell.json.
  readonly property string barPosition: IslandGeometry.edge(caps.barState ? shell.bar.position : jsonPosition)
  readonly property bool barVertical: IslandGeometry.isVertical(barPosition)
  readonly property bool barHidden: caps.barState ? shell.bar.barHidden === true : false

  // The bar's thickness on a screen: the host knows about notch floors and
  // vertical bars; without it fall back to the theme's sizes.
  function barSizeFor(screenName, fallback) {
    // Lobo reports widget height only. Include the outer gap and both
    // padding edges, overlapping the bottom border by one pixel.
    if (floatingIslands && !barVertical)
      return fallback + Math.max(Style.space(6), Style.gapsOut) + 2 * Style.space(3) - 1
    if (caps.barState) {
      var sizes = shell.bar.barSizes
      var size = sizes && sizes[screenName] ? Number(sizes[screenName]) : Number(shell.bar.barSize)
      if (size > 0) return size
    }
    return fallback
  }

  // Where to hang from, per screen: { center, length, kind } along the bar,
  // reported by the island's bar widget (the clock's slot, or its own spot)
  // or by IPC. "*" is used for screens nobody reported for.
  property var anchorMap: ({})
  property var _widgets: []

  function setAnchor(screenName, center, length, kind) {
    var key = String(screenName || "*")
    var old = anchorMap[key]
    var c = Math.round(Number(center)), l = Math.round(Number(length))
    if (isNaN(c) || isNaN(l) || l <= 0) return false
    if (old && old.center === c && old.length === l && old.kind === kind) return true
    var next = ({})
    for (var k in anchorMap) next[k] = anchorMap[k]
    next[key] = { center: c, length: l, kind: String(kind || "ipc") }
    anchorMap = next
    return true
  }
  function clearAnchor(screenName) {
    var key = String(screenName || "*")
    if (!anchorMap[key]) return
    var next = ({})
    for (var k in anchorMap) if (k !== key) next[k] = anchorMap[k]
    anchorMap = next
  }
  function anchorFor(screenName) {
    if (anchorMode === "center") return null
    return anchorMap[screenName] || anchorMap["*"] || null
  }

  // Bar widgets reach this service through bar.shell.serviceFor(), the
  // channel Omarchy's own bar hands third-party widgets.
  function registerWidget(w) {
    if (!w || _widgets.indexOf(w) !== -1) return
    _widgets = _widgets.concat([w])
  }
  function unregisterWidget(w) {
    _widgets = _widgets.filter(function(x) { return x !== w })
  }
  function refreshAnchors() {
    for (var i = 0; i < _widgets.length; i++) {
      try { if (_widgets[i] && typeof _widgets[i].reportAnchor === "function") _widgets[i].reportAnchor() }
      catch (e) { }
    }
  }

  // Left click on the clock. Right and middle stay with Omarchy's clock.
  function clockClicked(screen) {
    if (clockClick === "omarchy" && isOnBar("omarchy.clock")) {
      Quickshell.execDetached(["omarchy-shell", "omarchy.clock", "toggle"])
      return false
    }
    if (clockClick === "notifications") return openOn(notificationsEnabled ? "notifications" : "calendar", screen, "clock")
    if (clockClick === "calendar") return openOn("calendar", screen, "clock")
    togglePanelFrom(screen)
    return true
  }

  // Opens the island on `name`, or closes it if it's already up there.
  function openOn(name, screen, anchor) {
    if (!pages.includes(name)) return false
    if (pinned && page === name && (!anchor || openAnchor === anchor)
        && (!monitorTargets.includes(screen) || panelScreen === screen)) {
      pinned = false
      return true
    }
    showPage(name)
    if (anchor === "corner") cornerPanelRequested(screen)
    if (anchor) openAnchor = anchor
    ownership.pinAt(screen)
    return true
  }

  // Omarchy's world clock and weather next to the clock: where they sit on
  // each screen's bar, as the island's bar widget found them, so a left
  // click on them opens the island's World page instead of their popups.
  readonly property bool barClicks: cfg.barClicks
  readonly property var sideWidgets: [
    { id: "omarchy.elsewhen", page: "world" },
    { id: "omarchy.weather", page: "world" }
  ]
  property var sideMap: ({})
  function setSideZones(screenName, zones) {
    var key = String(screenName || "*")
    var next = ({})
    for (var k in sideMap) next[k] = sideMap[k]
    if (JSON.stringify(next[key] || []) === JSON.stringify(zones || [])) return
    next[key] = zones || []
    sideMap = next
  }
  function sideZonesFor(screenName) {
    if (!barClicks) return []
    return sideMap[screenName] || sideMap["*"] || []
  }

  // Which page of the open island is showing. Goes back to the default one
  // every time the island closes.
  readonly property var pages: ["home", "focus", "calendar", "world"]
    .concat(notificationsEnabled ? ["notifications"] : [])
  property string page: defaultPage
  property bool notificationHistoryView: false
  onDefaultPageChanged: if (!isOpen) page = defaultPage
  property string tabHint: ""
  // Where the open island hangs: "clock" (centred) or "corner" (opened from the corner pill).
  property string openAnchor: "clock"
  // The day picked on the calendar page; "" is today.
  property string calendarDay: ""
  function showPage(name) {
    if (pages.indexOf(name) === -1) return false
    page = name
    return true
  }
  function islandClosed() {
    if (peekReason === "notification" || peekReason === "agent" || peekReason === "agentWaiting") dismissPeek()
    calendarDay = ""
    notificationHistoryView = false
    tabHint = ""
    openAnchor = "clock"
    wantsKeyboard = false
    keyboardGrab = false
    page = defaultPage
  }

  // ------------------------------------------------------------- media

  readonly property var players: Mpris.players ? Mpris.players.values : []
  // The setting controls every live media surface, not just the Home card.
  readonly property bool mediaEnabled: cfg.showMedia
  readonly property var player: IslandModel.pickPlayer(players, mediaEnabled)
  readonly property bool hasMedia: !!player && !!(player.trackTitle || player.trackArtist)
  readonly property bool playing: !!player && player.playbackState === MprisPlaybackState.Playing
  readonly property string title: player ? (player.trackTitle || "") : ""
  readonly property string artist: player ? (player.trackArtist || "") : ""
  readonly property string album: player ? (player.trackAlbum || "") : ""
  readonly property string source: player ? (player.identity || "") : ""
  readonly property string artUrl: player && player.trackArtUrl ? player.trackArtUrl : ""
  readonly property real position: player && player.positionSupported ? player.position : 0
  readonly property real length: player && player.lengthSupported ? player.length : 0

  readonly property bool canTogglePlaying: !!player && player.canTogglePlaying
  readonly property bool canGoNext: !!player && player.canGoNext
  readonly property bool canGoPrevious: !!player && player.canGoPrevious
  readonly property bool canSeek: !!player && player.canSeek && length > 0

  readonly property bool canShuffle: !!player && player.canControl && player.shuffleSupported
  readonly property bool canRepeat: !!player && player.canControl && player.loopSupported
  readonly property bool shuffleOn: canShuffle && player.shuffle
  readonly property string repeatMode: !canRepeat ? "off" : player.loopState === MprisLoopState.Track
    ? "track" : player.loopState === MprisLoopState.Playlist ? "playlist" : "off"

  function toggleShuffle() { if (canShuffle) player.shuffle = !player.shuffle }
  function cycleRepeat() {
    if (canRepeat) player.loopState = repeatMode === "off" ? MprisLoopState.Playlist
      : repeatMode === "playlist" ? MprisLoopState.Track : MprisLoopState.None
  }
  function togglePlaying() { if (canTogglePlaying) player.togglePlaying() }
  function next() { if (canGoNext) player.next() }
  function previous() { if (canGoPrevious) player.previous() }
  function seekTo(fraction) {
    if (!canSeek || !Number.isFinite(fraction)) return
    player.position = Math.max(0, Math.min(1, fraction)) * length
  }

  // How many corner glances are showing a progress ring and need a live position.
  property int positionWanted: 0
  readonly property bool lyricsPlayerOpen: islandWindows.instances.some(window => window.lyricsPlayerVisible)
  readonly property bool mediaHomeVisible: isOpen && !lyricsPlayerOpen && page === "home"

  // MprisPlayer.position is computed on read but never notifies on its own;
  // Quickshell's docs say to emit positionChanged() on a timer while playing.
  // Only the open island shows the position; closed, nothing needs it.
  Timer {
    interval: 1000
    repeat: true
    running: root.playing && (root.mediaHomeVisible || root.lyricsPlayerOpen || root.positionWanted > 0)
    triggeredOnStart: true
    onTriggered: if (root.player) root.player.positionChanged()
  }

  property string _lastTrackKey: ""
  onMediaEnabledChanged: {
    if (mediaEnabled) return
    trackSettle.stop()
    _lastTrackKey = ""
    if (peekReason === "track" || peekReason === "lyrics") dismissPeek()
  }
  onTitleChanged: trackSettle.restart()
  onArtistChanged: trackSettle.restart()

  // Players publish title and artist in separate updates; wait for both to
  // land before deciding whether this is a genuinely new track.
  Timer {
    id: trackSettle
    interval: 150
    onTriggered: {
      if (!root.mediaEnabled || !root.hasMedia) {
        root._lastTrackKey = ""
        return
      }
      var key = root.title + "\u0001" + root.artist
      if (key === root._lastTrackKey) return
      var first = root._lastTrackKey === ""
      root._lastTrackKey = key
      if (!first) {
        root.nudge()
        root.peek("track")
      }
    }
  }

  // ------------------------------------------------------------- lyrics

  // Synced lyrics from lrclib.net (LyricsService.qml, loaded only while the
  // setting is on); the service writes what the island shows into these.
  readonly property bool lyricsEnabled: cfg.lyrics && cfg.showMedia
  readonly property string lyricsState: lyricsLoader.item ? lyricsLoader.item.status : "off"
  readonly property string lyricLine: lyricsLoader.item ? lyricsLoader.item.current : ""
  readonly property string lyricNext: lyricsLoader.item ? lyricsLoader.item.next : ""
  readonly property var lyricLines: lyricsLoader.item ? lyricsLoader.item.lines : []
  readonly property int lyricIndex: lyricsLoader.item ? lyricsLoader.item.index : -1
  Loader {
    id: lyricsLoader
    active: root.lyricsEnabled
    onActiveChanged: if (active) setSource(Qt.resolvedUrl("LyricsService.qml"), { island: root })
      else setSource("")
    Component.onCompleted: if (active) setSource(Qt.resolvedUrl("LyricsService.qml"), { island: root })
  }

  // ------------------------------------------------------------- focus timer

  readonly property int focusMinutes: cfg.focusMinutes
  readonly property int breakMinutes: cfg.breakMinutes
  readonly property string timerPhase: focusTimer.phase
  readonly property int timerRounds: focusTimer.rounds
  readonly property bool timerRunning: focusTimer.running
  readonly property bool timerTest: focusTimer.testRun
  readonly property int timerRemaining: focusTimer.remaining
  readonly property int timerTotal: focusTimer.total
  readonly property bool timerActive: focusTimer.active
  readonly property var focusFinish: activeCue?.channel === "center" && activeCue.kind === "focusComplete"
    ? activeCue.payload : null
  function timerRemainingAt(time) { return focusTimer.remainingAt(time) }
  property int focusDisplayConsumers: 0
  function adjustFocusDisplayConsumers(delta) {
    focusDisplayConsumers = Math.max(0, focusDisplayConsumers + delta)
  }
  FocusTimer {
    id: focusTimer
    configuration: root.cfg
    displayActive: root.focusDisplayConsumers > 0
    onPhaseEnded: (finished, completed, rounds, deadline, totalMs) =>
      root.announceFocus(finished, completed, rounds, deadline, totalMs)
  }
  function toggleTimer() { focusTimer.toggle() }
  function startFocusTest() {
    if (!focusTimer.startTest()) return false
    pinned = false
    focusTestStarted()
    return true
  }
  signal focusTestStarted()
  function startFocus(minutes) {
    if (timerActive || !focusTimer.startWithDuration(minutes)) return false
    saveSetting("focusMinutes", minutes)
    return true
  }
  function clearFocusFinish() {
    if (centerCueKind === "focusComplete") dismissCue()
  }
  function resetTimer() { clearFocusFinish(); focusTimer.reset() }
  function skipTimer() { clearFocusFinish(); focusTimer.skip() }
  function announceFocus(finished, completed, rounds, deadline, totalMs) {
    if (!completed) return
    if (finished === "focus") {
      var id = "focus-complete:" + rounds + ":" + deadline
      var shouldShowLensFinish = cfg.floating && !isOpen && !cueQuiet
      if (shouldShowLensFinish) {
        var cornerRings = cfg.cornerMode && cfg.statusStrip && cfg.cornerDroplet && cfg.cornerStyle === "rings"
        var animateFinish = animate && (!cornerRings || cfg.ringActivity)
        var finish = animateFinish ? { id: id, phase: finished, rounds: rounds,
          totalMs: totalMs, at: Date.now(), style: cfg.focusFinish } : null
        showCenterCue("focusComplete",
          animateFinish ? FocusMotion.finishTime(cfg.focusFinish) + FocusMotion.checkMs : FocusMotion.checkMs, id, finish)
      }
      if (!cueQuiet && !shouldShowLensFinish && !centerCueKind)
        Quickshell.execDetached(["notify-send", "-a", "Island", "--", tr("focusDone"),
          totalMs === FocusModel.testDurationMs ? "" : tr("takeBreak", Math.round(timerTotal / 60))])
      return
    }
    if (!cueQuiet || notificationsLive) Quickshell.execDetached(["notify-send", "-a", "Island", "--", tr("breakOver"), tr("readyAgain")])
    peek("timer")
  }
  function setFocusMinutes(minutes) {
    if (timerActive) return false
    saveSetting("focusMinutes", Math.max(1, Math.min(120, Math.round(minutes))))
    return true
  }
  // ------------------------------------------------------------- quick toggles

  // Omarchy only reveals its inactive bar indicators while the pointer is on
  // the bar's center, which the island now owns, so the island carries them.
  // Third-party plugins can't reach Omarchy's services directly; everything
  // goes through the same IPC and commands the indicators use.
  property bool nightLight: false
  // The live server owns DND. A delayed toggleState reply must not undo a press.
  property bool externalDnd: false
  readonly property bool doNotDisturb: notify ? notify.doNotDisturb : externalDnd
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/notifications/quiet.json"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: { try { root.externalDnd = JSON.parse(text())?.dnd === true } catch (_) { root.externalDnd = false } }
    onLoadFailed: root.externalDnd = false
  }
  // Focus work, including a paused focus phase, is quiet time. Breaks remain
  // interruptible unless Do Not Disturb is also enabled.
  readonly property bool cueQuiet: captureDemo || doNotDisturb || (timerActive && timerPhase === "focus")
  onCueQuietChanged: {
    if (!cueQuiet || !cueState.active || CuePolicy.allowedWhileQuiet(cueState.active.kind)) return
    dismissCue()
  }
  property bool stayAwake: false
  property bool recording: false
  property int reminderCount: 0
  property var omarchyReminders: []

  function toggleNightLight() { runToggle(["omarchy-shell", "nightlight", "toggle"]) }
  function toggleDoNotDisturb() {
    // The island's own server answers directly instead of over IPC.
    if (notify) { notify.setDnd(!notify.doNotDisturb); return }
    runToggle(["omarchy-shell", "notifications", "toggleDnd"])
  }
  function toggleStayAwake() { runToggle(["omarchy-shell", "idle", "toggle"]) }
  function toggleRecording() {
    runToggle(recording ? ["omarchy-capture-screenrecording", "--stop-recording"]
      : ["omarchy-menu", "toggle", "trigger.capture.screenrecord"])
  }
  function openReminders() {
    runToggle(reminderCount > 0 ? ["omarchy-reminder", "show"] : ["omarchy-reminder", "-i"])
  }

  function runToggle(command) {
    Quickshell.execDetached(command)
    toggleSettle.restart()
  }
  function refreshToggles() { if (!toggleState.running) toggleState.running = true }

  Timer {
    id: toggleSettle
    interval: 500
    onTriggered: root.refreshToggles()
  }

  // One line per toggle, in a fixed order, so a slow command can't shuffle
  // them. pgrep prints a count and exits 1 when nothing matches.
  Process {
    id: toggleState
    command: ["bash", "-c", "omarchy-shell nightlight status; "
      + "omarchy-shell idle status; pgrep -c -f '^gpu-screen-recorder'; omarchy-reminder show --json"]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = text.split("\n")
        function json(i) { try { return JSON.parse(lines[i]) } catch (e) { return {} } }
        root.nightLight = json(0).enabled === true
        root.stayAwake = json(1).stayAwake === true
        root.recording = Number(lines[2]) > 0
        root.reminderCount = Number(json(3).count || 0)
        root.omarchyReminders = AgendaModel.parseOmarchyReminders(json(3))
      }
    }
  }

  // ------------------------------------------------------------- actions

  // Launchers for Omarchy's tools. The island lets go first and the command
  // waits a moment, so a screenshot or the picker doesn't catch the island.
  function runAction(command) {
    closePanel()
    Quickshell.execDetached(["sh", "-c", "sleep 0.4; exec \"$@\"", "sh"].concat(command))
  }
  function screenshot() { runAction(["omarchy-capture-screenshot"]) }
  function pickColor() { runAction(["hyprpicker", "-a"]) }
  function openClipboard() { runAction(["omarchy-menu-clipboard"]) }
  function openEmoji() { runAction(["omarchy-menu-emoji"]) }
  function openWeather() { runAction(["omarchy-shell", "omarchy.weather", "toggle"]) }

  // ------------------------------------------------------------- weather

  // Current conditions from wttr.in, at the place Omarchy's weather widget
  // was set to (weather.json) or by IP. Refreshed every 20 minutes and kept
  // on failure so the island never flashes an empty pill.
  property var cachedWeather: null
  readonly property var weather: weatherOn ? cachedWeather : null
  property string weatherQuery: ""
  property bool weatherLocationLoaded: false
  readonly property string weatherRequestKey: JSON.stringify([weatherQuery, lang])
  readonly property string weatherGlyph: weather
    ? IslandModel.weatherIcon(weather.code, weather.hour < 6 || weather.hour >= 19) : ""

  function refreshWeather() {
    if (!weatherOn || !weatherLocationLoaded || weatherFetch.running) return
    weatherFetch.requestKey = weatherRequestKey
    weatherFetch.command = ["curl", "-fsS", "--max-time", "8", "--max-filesize", "200000",
      "https://wttr.in/" + weatherQuery + "?format=j1&lang=" + lang]
    weatherFetch.running = true
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/settings/weather.json"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var place = JSON.parse(text())
        var lat = parseFloat(place.latitude), lon = parseFloat(place.longitude)
        root.weatherQuery = !isNaN(lat) && !isNaN(lon) ? lat + "," + lon
          : encodeURIComponent(String(place.name || "").trim())
      } catch (e) {
        root.weatherQuery = ""
      }
      root.weatherLocationLoaded = true
    }
    onLoadFailed: { root.weatherQuery = ""; root.weatherLocationLoaded = true }
  }

  onWeatherLocationLoadedChanged: refreshWeather()
  onWeatherRequestKeyChanged: refreshWeather()
  readonly property bool weatherOn: cfg.weather
  onWeatherOnChanged: refreshWeather()

  Process {
    id: weatherFetch
    property string requestKey: ""
    onExited: {
      if (requestKey !== root.weatherRequestKey) Qt.callLater(root.refreshWeather)
    }
    stdout: StdioCollector {
      onStreamFinished: {
        if (!root.weatherOn || weatherFetch.requestKey !== root.weatherRequestKey) return
        if (root.applyWeatherText(text)) root._weatherRaw = text
      }
    }
  }

  // The last good report as wttr.in sent it, so switching units doesn't
  // need a new request.
  property string _weatherRaw: ""
  function applyWeatherText(raw) {
    var report = IslandModel.parseWeather(raw, lang, imperial)
    if (!report) return false
    report.hour = new Date().getHours()
    cachedWeather = report
    return true
  }
  onImperialChanged: if (weatherOn) applyWeatherText(_weatherRaw)

  readonly property bool weatherOnBar: isOnBar("omarchy.weather")
  function openForecast() {
    if (weatherOnBar) runAction(["omarchy-shell", "omarchy.weather", "toggle"])
  }
  // Omarchy's weather widget has its own place picker; without it on the
  // bar, the file it reads is opened instead.
  function changeWeatherPlace() {
    if (weatherOnBar) runAction(["omarchy-shell", "omarchy.weather", "edit"])
    else runAction(["sh", "-c", 'command -v omarchy-launch-config-editor >/dev/null && exec omarchy-launch-config-editor "$1" || exec xdg-open "$1"',
      "sh", Quickshell.env("HOME") + "/.local/state/omarchy/settings/weather.json"])
  }

  // ------------------------------------------------------------- world

  // The cities of Omarchy's elsewhen widget (its entry in shell.json, read
  // only), or the island's own list when it has one. No cities, no world.
  readonly property var worldCities: cfg.cities.length > 0 ? cfg.cities
    : (elsewhenEntry ? IslandSettings.parseCities(elsewhenEntry.cities !== undefined ? elsewhenEntry.cities : elsewhenEntry.zones) : [])
  readonly property bool elsewhenOnBar: isOnBar("omarchy.elsewhen")
  // The island's setting, else elsewhen's, else what the locale does.
  readonly property bool hour24: cfg.hour24 !== null ? cfg.hour24
    : (elsewhenEntry && (elsewhenEntry.hour24 === true || elsewhenEntry.hour24 === false) ? elsewhenEntry.hour24
      : String(locale.timeFormat(Locale.ShortFormat)).toLowerCase().indexOf("a") === -1)
  property var zoneProbe: ({})
  property real zoneProbeAt: 0
  property string zoneProbeKey: ""
  readonly property var worldZones: worldCities.map(function(city) { return city.zone })
    .filter(function(zone, i, zones) { return zones.indexOf(zone) === i }).sort()
  readonly property string worldKey: worldZones.join("|")
  readonly property bool worldVisible: isOpen && !lyricsPlayerOpen && page === "world"
  property real worldNow: Date.now()
  // True while some screen has the island open; the world clock only ticks
  // then.
  readonly property bool isOpen: panelScreen !== ""
  property string previousPanelScreen: ""
  onPanelScreenChanged: {
    if (panelScreen && previousPanelScreen && panelScreen !== previousPanelScreen) {
      wantsKeyboard = false
      keyboardGrab = false
    }
    previousPanelScreen = panelScreen
  }
  readonly property var worldRows: {
    var rows = []
    for (var i = 0; i < worldCities.length; i++) {
      var row = IslandModel.worldRow(worldCities[i], zoneProbe, worldNow, hour24)
      if (row) rows.push(row)
    }
    return rows
  }

  function refreshWorld() {
    worldTick.stop()
    if (!worldVisible) return
    var now = Date.now()
    worldNow = now
    if (worldKey !== "" && !zoneProbeRun.running && IslandModel.zoneProbeDue(worldKey, zoneProbeKey, now, zoneProbeAt)) {
      zoneProbeRun.key = worldKey
      zoneProbeRun.result = null
      zoneProbeRun.command = IslandModel.zoneProbeCommand(worldZones, now)
      zoneProbeRun.running = true
    }
    worldTick.interval = IslandIdle.msUntilNextMinute(now) + 20
    worldTick.restart()
  }
  onWorldKeyChanged: refreshWorld()
  onWorldVisibleChanged: refreshWorld()
  onIsOpenChanged: {
    if (isOpen) clearFocusFinish()
    else islandClosed()
    refreshIconsForSettings()
  }

  Process {
    id: zoneProbeRun
    property string key: ""
    property var result: null
    stdout: StdioCollector { onStreamFinished: zoneProbeRun.result = IslandModel.parseZoneProbe(text) }
    onExited: code => {
      if (key !== root.worldKey) { root.refreshWorld(); return }
      if (code === 0 && result && Object.keys(result).length > 0) {
        root.zoneProbe = result
        root.zoneProbeKey = key
        root.zoneProbeAt = Date.now()
      }
    }
  }
  Timer { id: worldTick; onTriggered: root.refreshWorld() }

  Timer {
    interval: 20 * 60 * 1000
    running: root.weatherOn
    repeat: true
    onTriggered: root.refreshWeather()
  }

  // ------------------------------------------------------------- agenda

  // The island's own events live in a small file of their own (data, not
  // configuration), written atomically. Omarchy's reminders are listed
  // alongside, and an optional command can add events from elsewhere
  // (khal, gcalcli…), one "YYYY-MM-DD<TAB>HH:MM<TAB>title" per line.
  readonly property string agendaDir: Quickshell.env("HOME") + "/.local/state/omarchy/island"
  property var localEvents: []
  property var externalEvents: []
  // From .ics calendars (icsSources): vdirsyncer folders, files, private
  // iCal links. Read only, like the external ones.
  property var icsEvents: []
  readonly property var allEvents: localEvents.concat(externalEvents, icsEvents)

  FileView {
    id: eventsFile
    path: root.agendaDir + "/events.json"
    printErrors: false
    atomicWrites: true
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var data = JSON.parse(text())
        root.localEvents = AgendaModel.cleanAll(Array.isArray(data) ? data : data.events)
      } catch (e) {
        console.warn("island: events.json is not valid JSON; leaving it as it is")
      }
    }
    onLoadFailed: root.localEvents = []
  }

  Process {
    id: agendaDirMaker
    command: ["mkdir", "-p", root.agendaDir]
    property var then: null
    onExited: if (then) { var t = then; then = null; t() }
  }

  function saveEvents(list) {
    var stored = list.map(function(e) {
      return { id: e.id, date: e.date, time: e.time, title: e.title, repeat: e.repeat, remind: e.remind }
    })
    localEvents = AgendaModel.cleanAll(stored)
    var body = JSON.stringify({ version: 1, events: stored }, null, 2) + "\n"
    agendaDirMaker.then = function() { eventsFile.setText(body) }
    agendaDirMaker.running = true
  }

  // fields: { date, time, title, repeat, remind }. Returns the event, or
  // null when it isn't valid (no title, bad date or time).
  function addEvent(fields) {
    var time = AgendaModel.normalizeTime(fields.time)
    if (time === null) return null
    var ev = AgendaModel.clean({ id: AgendaModel.newId(Date.now()), date: fields.date, time: time,
      title: fields.title, repeat: fields.repeat, remind: fields.remind })
    if (!ev) return null
    saveEvents(localEvents.concat([ev]))
    return ev
  }
  function updateEvent(id, fields) {
    var time = AgendaModel.normalizeTime(fields.time)
    if (time === null) return null
    var next = null
    var list = localEvents.map(function(e) {
      if (e.id !== id) return e
      next = AgendaModel.clean({ id: id, date: fields.date, time: time, title: fields.title,
        repeat: fields.repeat, remind: fields.remind })
      return next || e
    })
    if (next) saveEvents(list)
    return next
  }
  function removeEvent(id) {
    saveEvents(localEvents.filter(function(e) { return e.id !== id }))
  }
  function eventsOn(iso) { return AgendaModel.eventsOn(displayEvents, iso) }

  // Hands an event of today to Omarchy's reminders, reminderLead minutes
  // before it. False when that moment has already passed.
  function remindViaOmarchy(ev, on) {
    var mins = AgendaModel.minutesUntil(ev, on, new Date())
    if (mins === null) return false
    var lead = ev.remind === null || ev.remind === undefined ? cfg.reminderLead : ev.remind
    var wait = mins - lead
    if (wait < 1) return false
    // omarchy-reminder has no "--"; a title that starts with "-" must not read as an option downstream.
    Quickshell.execDetached(["omarchy-reminder", String(wait), ev.title.charAt(0) === "-" ? "\u2022 " + ev.title : ev.title])
    toggleSettle.restart()
    return true
  }

  // The island's own reminder: a glance and a notification when an event
  // is reminderLead minutes away. Each fires once per day.
  property var _fired: ({})
  property string _reminderDay: ""
  property real _reminderDeadline: 0
  property real _reminderCheckedAt: 0
  property int _reminderZoneOffset: 0
  onAllEventsChanged: scheduleReminders()
  readonly property int reminderLead: cfg.reminderLead
  onReminderLeadChanged: scheduleReminders()
  function scheduleReminders() {
    agendaAlarm.stop()
    if (allEvents.length === 0) return
    var now = new Date()
    _reminderCheckedAt = now.getTime()
    _reminderZoneOffset = now.getTimezoneOffset()
    var day = AgendaModel.isoDate(now)
    if (day !== _reminderDay) {
      _fired = ({})
      _reminderDay = day
    }
    var due = AgendaModel.dueReminders(allEvents, now, reminderLead)
    for (var i = 0; i < due.length; i++) {
      if (_fired[due[i].key]) continue
      _fired[due[i].key] = true
      var ev = due[i].event
      var note = { title: ev.title, time: ev.time, minutes: due[i].minutes }
      Quickshell.execDetached(["notify-send", "-a", "Island", "--", ev.title,
        due[i].minutes > 0 ? tr("eventIn", due[i].minutes) + " · " + ev.time : tr("eventNow")])
      peek("agenda", 8000, "", note)
    }
    _reminderDeadline = AgendaModel.reminderDeadline(allEvents, now, reminderLead, _fired)
    agendaAlarm.interval = Math.max(25, _reminderDeadline - now.getTime())
    agendaAlarm.restart()
  }
  Timer { id: agendaAlarm; onTriggered: root.scheduleReminders() }
  // Qt timers can be paused by suspend. Check the wall clock without
  // walking the agenda unless a deadline was crossed or the clock changed.
  Timer {
    interval: 20000
    repeat: true
    running: root.allEvents.length > 0
    onTriggered: {
      var now = new Date()
      if (AgendaModel.reminderNeedsRefresh(now, root._reminderDeadline, root._reminderCheckedAt, root._reminderZoneOffset))
        root.scheduleReminders()
      else root._reminderCheckedAt = now.getTime()
    }
  }

  readonly property string agendaSource: cfg.agendaCommand.trim()
  onAgendaSourceChanged: {
    externalEvents = []
    refreshExternal()
  }
  function refreshExternal() {
    if (agendaSource === "" || agendaRun.running) return
    agendaRun.sourceKey = agendaSource
    agendaRun.command = ["bash", "-c", agendaSource]
    agendaRun.running = true
  }
  Process {
    id: agendaRun
    property string sourceKey: ""
    stdout: StdioCollector { id: agendaOutput; waitForEnd: true }
    onExited: code => {
      if (sourceKey !== root.agendaSource) Qt.callLater(root.refreshExternal)
      else if (code === 0) root.externalEvents = AgendaModel.parseExternal(agendaOutput.text)
    }
  }
  Timer {
    interval: 15 * 60 * 1000
    repeat: true
    running: root.agendaSource !== ""
    onTriggered: root.refreshExternal()
  }

  // The loader frames local timezone metadata separately from calendar input.
  readonly property var icsSourceList: String(cfg.icsSources || "").split(",")
    .map(function(s) { return s.trim() }).filter(function(s) { return s !== "" })
  function refreshIcs() {
    if (icsSourceList.length === 0) { icsEvents = []; return }
    if (icsRun.running) { icsRun.again = true; return }
    // The sources go in the environment, not the arguments: a private link in
    // argv is readable by every local process.
    icsRun.sourceKey = icsKey
    icsRun.environment = { "ISLAND_ICS_SOURCES": icsKey }
    icsRun.command = ["bash", decodeURIComponent(String(Qt.resolvedUrl("scripts/ics-fetch.sh")).replace(/^file:\/\//, ""))]
    icsRun.running = true
  }
  // Any setting rebuilds the list; only a real change reloads.
  readonly property string icsKey: icsSourceList.join("\n")
  onIcsKeyChanged: { icsEvents = []; refreshIcs() }
  Component.onCompleted: {
    refreshExternal()
    refreshIcs()
    probeLiquidBackend()
    if (idleTicking) idleTick.arm()
    if (iconWanted) refreshIcons()
    if (motionActive) glanceTick.arm()
  }
  Process {
    id: icsRun
    property bool again: false
    property string sourceKey: ""
    stdout: StdioCollector { id: icsOutput; waitForEnd: true }
    onExited: code => {
      if (code === 0 && sourceKey === root.icsKey) {
        var events = IcsModel.parseFetch(icsOutput.text, { now: new Date() })
        if (events !== null) root.icsEvents = events
      }
      if (again) { again = false; Qt.callLater(root.refreshIcs) }
    }
  }
  Timer {
    interval: Math.max(5, root.cfg.icsRefresh) * 60 * 1000
    repeat: true
    running: root.icsSourceList.length > 0
    onTriggered: root.refreshIcs()
  }

  // ------------------------------------------------------------- osd

  // The last OSD Omarchy asked for, shown as a peek instead of its own card.
  // The section the settings window opens on.
  property string settingsStart: IslandSettings.DEFAULT_SECTION
  Loader {
    id: preferences
    active: false
    sourceComponent: FloatingWindow {
      visible: true
      title: "Notch Settings"
      implicitWidth: 880
      implicitHeight: 660
      minimumSize: Qt.size(680, 440)
      color: IslandCommons.Color.bar.background
      onVisibleChanged: if (!visible) Qt.callLater(() => preferences.active = false)
      property alias form: settingsForm
      SettingsView {
        id: settingsForm
        palette.windowText: IslandCommons.Color.bar.text
        palette.window: IslandCommons.Color.bar.background
        anchors.fill: parent
        island: root
        section: root.settingsStart
      }
    }
  }

  readonly property bool cornerVolumeVisible: islandWindows.instances.some(window => window.cornerVolumeOpen)
  readonly property Levels levels: Levels { island: root }

  function showOsd(payloadJson, fromControlCommand) {
    var next = IslandModel.osdState(payloadJson)
    if (!next) return false
    // An explicit hardware control gets feedback during Focus/DND, but a
    // passive level watcher or a generic OSD message still stays quiet.
    next.directControl = fromControlCommand === true && next.levelControl
    // The island needs a moment to grow, so short OSDs get a little longer;
    // a zero duration stays up until "osd close".
    peek("osd", next.duration > 0 ? Math.max(1600, next.duration) : 0, "", next)
    return true
  }

  IpcHandler {
    target: "osd"
    enabled: root.osdLive
    function show(payloadJson: string): string { return root.showOsd(payloadJson, true) ? "ok" : "invalid" }
    function close(): string { root.dismissPeek("osd"); return "ok" }
    function state(): string { return root.peeking && root.peekReason === "osd" ? "open" : "closed" }
    function ping(): string { return "ok" }
  }

  // ------------------------------------------------------------- notifications

  // Off by default. "island" makes the island the desktop's notification
  // server: Omarchy's notifications plugin is disabled (only one server can
  // draw them) and the island shows them as a glance and on their own page.
  readonly property bool notificationsEnabled: cfg.notifications === "island"
  // From shell.json: whether Omarchy's own server has stepped aside.
  property bool omarchyNotificationsDisabled: false
  // The probe never came back; given back to Omarchy for this session.
  property bool notifyFailed: false
  property bool _notifyBounce: false
  property int _probeTries: 0
  property bool _configRead: false
  // Both keys: the setting *and* Omarchy's plugin off. Re-enabling Omarchy's
  // by hand makes the island stand by instead of drawing every
  // notification a second time.
  readonly property bool notificationsLive: notificationsEnabled && omarchyNotificationsDisabled && !notifyFailed
  readonly property bool notificationsStandby: notificationsEnabled && !omarchyNotificationsDisabled
  readonly property var notify: notifyLoader.item
  readonly property int unread: captureDemo ? 2 : (notify ? notify.unread : 0)
  readonly property int activeDownloads: !captureDemo && notify ? notify.activeDownloads : 0

  // Capture changes presentation only. The live notification server, history,
  // and reminder scheduler keep their real data and their usual file paths.
  property string captureToken: ""
  readonly property bool captureDemo: captureToken !== ""
  property var captureRows: []
  readonly property var displayEvents: captureDemo ? captureEvents : allEvents
  property var captureEvents: []
  Timer { id: captureExpiry; interval: 5 * 60 * 1000; onTriggered: root.stopCaptureDemo() }
  function startCaptureDemo(token) {
    if (!notify?.bound || captureDemo || !/^capture-[A-Za-z0-9]{8,32}$/.test(token)) return false
    stopKeyboard(false)
    dismissCue()
    var now = Date.now()
    captureRows = NM.parseStore(JSON.stringify({ rows: [
      { app: "Messages", appIcon: "internet-chat", summary: "Sam", body: "Lunch at 1? The new place on 5th.", time: now - 120000 },
      { app: "Mail", appIcon: "mail-unread", summary: "Weekly report", body: "The draft is ready for review.", time: now - 840000 },
      { app: "Calendar", appIcon: "x-office-calendar", summary: "Design review", body: "Starts in 15 minutes", time: now - 2460000, read: true },
      { app: "Updates", appIcon: "system-software-update", summary: "Updates available", body: "12 packages can be updated.", time: now - 5700000, read: true }
    ] }), 0)
    var day = new Date()
    captureEvents = AgendaModel.cleanAll([
      { id: "demo1", date: AgendaModel.isoDate(day), time: "16:30", title: "Design review", repeat: "none" },
      { id: "demo2", date: AgendaModel.isoDate(day), time: "09:00", title: "Team sync", repeat: "weekly" },
      { id: "demo3", date: AgendaModel.isoDate(day), time: "13:00", title: "Lunch with Sam", repeat: "none" }
    ])
    captureToken = token
    captureExpiry.restart()
    return true
  }
  function stopCaptureDemo() {
    closePanel()
    captureToken = ""
    captureRows = []
    captureEvents = []
    captureExpiry.stop()
  }

  // ------------------------------------------------------------- privacy

  // Apps using the microphone or the camera right now (PrivacyService.qml,
  // only loaded while privacyDots is on).
  property var micApps: []
  property var cameraApps: []
  readonly property bool micInUse: cfg.privacyDots && micApps.length > 0
  readonly property bool cameraInUse: cfg.privacyDots && cameraApps.length > 0
  readonly property var privacyNote: PrivacyModel.label({ mic: micInUse ? micApps : [], camera: cameraInUse ? cameraApps : [] })
  readonly property string privacyLabel: privacyNote ? tr(privacyNote.key, privacyNote.arg) : ""
  Loader {
    id: privacyLoader
    active: root.cfg.privacyDots
    onActiveChanged: if (active) setSource(Qt.resolvedUrl("PrivacyService.qml"), { island: root })
      else setSource("")
    Component.onCompleted: if (active) setSource(Qt.resolvedUrl("PrivacyService.qml"), { island: root })
  }

  // ------------------------------------------------------------- agents

  // What AI coding agents are doing, as their hooks tell it over IPC
  // (AgentModel). Nothing is polled: a single timer waits for the next
  // session to expire and is stopped while there are none.
  property var agentHookSessions: []
  property var codexWindowWaits: []
  readonly property var agentSessions: AgentModel.withCodexWaits(agentHookSessions, codexWindowWaits)
  readonly property var agentNote: activeCue?.reason === "agent" || activeCue?.reason === "agentWaiting"
    ? activeCue.payload : null
  readonly property var agentSummary: AgentModel.summary(agentSessions)
  readonly property var waitingAgents: cfg.agents
    ? agentSessions.filter(session => session.state === "waiting") : []
  readonly property bool agentsWaiting: waitingAgents.length > 0
  readonly property bool agentsOn: cfg.agents
  readonly property int agentStaleMs: cfg.agentStale * 60000
  onAgentsOnChanged: if (!agentsOn) {
    agentHookSessions = []
    codexWindowWaits = []
    if (agentNote) dismissPeek()
    agentSchedule()
  }
  onAgentStaleMsChanged: agentSchedule()

  Timer {
    id: agentTimer
    onTriggered: {
      root.agentHookSessions = AgentModel.prune(root.agentHookSessions, Date.now(), root.agentStaleMs)
      root.agentSchedule()
    }
  }
  function agentSchedule() {
    var ms = AgentModel.nextPruneDelay(agentHookSessions, Date.now(), agentStaleMs)
    if (ms <= 0) { agentTimer.stop(); return }
    agentTimer.interval = Math.min(ms, 2147483000)
    agentTimer.restart()
  }
  // Observe the recognized Codex terminal's waiting marker without touching
  // conversation logs or changing hook configuration.
  Instantiator {
    model: root.agentsOn ? Hyprland.toplevels : null
    delegate: QtObject {
      required property var modelData
      property string published: ""
      readonly property string waitingWindow: AgentModel.codexWaitAddress(
        modelData?.lastIpcObject?.initialClass ?? "", modelData?.title ?? "", modelData?.address ?? "")
      onWaitingWindowChanged: sync()
      function sync() {
        if (published === waitingWindow) return
        if (published) root.setCodexWindowWait(published, false)
        published = waitingWindow
        if (published) root.setCodexWindowWait(published, true)
      }
      Component.onCompleted: sync()
      Component.onDestruction: if (root && published) root.setCodexWindowWait(published, false)
    }
  }

  function setCodexWindowWait(address, waiting) {
    if (!cfg.agents) return
    const found = codexWindowWaits.find(session => session.observedWindow === address)
    if (waiting === !!found) return
    if (!waiting) {
      codexWindowWaits = AgentModel.remove(codexWindowWaits, found.key)
      if (activeCue?.id === found.key + ":waiting:" + found.updated) dismissPeek("agentWaiting")
      return
    }
    const session = AgentModel.codexWaitSession(address, Date.now())
    codexWindowWaits = [session].concat(codexWindowWaits)
    if (!AgentModel.codexHookWaiting(agentHookSessions, address)) offerAgentPeek(session)
  }

  function offerAgentPeek(session) {
    if (!cfg.agentPeek || isOpen || (peeking && peekReason === "osd")) return
    const note = AgentModel.peekNote(session)
    if (session.state === "waiting")
      peek("agentWaiting", cfg.agentPeekDuration, session.key + ":waiting:" + session.updated, note)
    else peek("agent", cfg.agentPeekDuration, "", note)
  }

  // One event from an agent: "ok", "invalid" or "off".
  Component {
    id: agentFileReader
    Process {
      id: reader
      property string path: ""
      property string runtimeDir: ""
      // The path must resolve, link by link, to exactly <runtime>/island-agent/<name>:
      // no linked parent, no linked file. Only then is it read (a regular file,
      // at most 8 KiB, 3 seconds) and removed; anything else is left alone, and
      // the hook's own sweep clears stale files.
      command: ["sh", "-c",
        'rt=$(realpath -- "$1" 2>/dev/null) || exit 0; f=$2; real=$(realpath -- "$f" 2>/dev/null) || exit 0; '
        + '[ "$real" = "$rt/island-agent/${f##*/}" ] && [ -f "$real" ] && [ ! -L "$f" ] || exit 0; '
        + 'timeout 3 head -c 8192 -- "$real"; rm -f -- "$real"',
        "sh", runtimeDir, path]
      running: true
      stdout: StdioCollector {
        onStreamFinished: {
          var f = AgentModel.parseJson(text)
          if (f) root.agentUpdate(f)
        }
      }
      onExited: { root.agentReaders = Math.max(0, root.agentReaders - 1); reader.destroy() }
    }
  }
  // Readers in flight; more than a few at once are refused.
  property int agentReaders: 0
  // Only a file named msg.<letters and digits> directly inside the island's
  // private directory; the reader then resolves it to confirm no link is
  // involved. Over the limit nothing is started (a rejected file is left for
  // the hook's sweep), so requests cannot fan out into processes.
  function readAgentFile(path) {
    var dir = Quickshell.env("XDG_RUNTIME_DIR")
    var prefix = dir + "/island-agent/"
    if (!dir || typeof path !== "string" || path.indexOf(prefix) !== 0
        || !/^msg\.[A-Za-z0-9]{1,32}$/.test(path.slice(prefix.length))) return "invalid"
    if (agentReaders >= 4) return "busy"
    agentReaders += 1
    agentFileReader.createObject(root, { path: path, runtimeDir: dir })
    return "ok"
  }

  function agentUpdate(fields) {
    if (!cfg.agents) {
      if (agentHookSessions.length > 0) agentHookSessions = []
      return "off"
    }
    var now = Date.now()
    var r = AgentModel.update(agentHookSessions, fields, now)
    if (r.invalid) return "invalid"
    agentHookSessions = AgentModel.prune(r.list, now, agentStaleMs)
    if (r.session && cfg.agentPeek && !isOpen && !(peeking && peekReason === "osd") && AgentModel.shouldPeek(r.prev, r.session)) {
      agentHookSessions = AgentModel.markPeeked(agentHookSessions, r.session.key, r.session.state)
      const observed = r.session.agent === "codex" && r.session.state === "waiting"
        && codexWindowWaits.some(session => session.observedWindow === r.session.address.toLowerCase())
      if (!observed) offerAgentPeek(r.session)
    }
    agentSchedule()
    return "ok"
  }
  function agentClear(name, id) {
    if (!cfg.agents) return "off"
    var n = AgentModel.cleanName(name)
    if (String(name || "") !== "" && n === "") return "invalid"
    if (n === "") agentHookSessions = []
    else if (String(id || "") === "") agentHookSessions = AgentModel.removeAgent(agentHookSessions, n)
    else agentHookSessions = AgentModel.remove(agentHookSessions, AgentModel.sessionKey(n, AgentModel.cleanId(id)))
    agentSchedule()
    return "ok"
  }
  function agentWindow(name, id, pid, address) {
    if (!cfg.agents) return "off"
    var n = AgentModel.cleanName(name)
    if (n === "") return "invalid"
    var r = AgentModel.setWindow(agentHookSessions, AgentModel.sessionKey(n, AgentModel.cleanId(id)), pid, address)
    if (!r.found) return "invalid"
    agentHookSessions = r.list
    return "ok"
  }

  // Raise the window an agent runs in. Only on a click: hyprctl is asked
  // then, never in the background.
  Process {
    id: agentGoTo
    property var session: null
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        var target = AgentModel.focusTarget(agentGoTo.session, NM.parseClients(text))
        agentGoTo.session = null
        // The address comes out of NM checked: 0x and hex.
        if (target) Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + target.focus + '" })'])
      }
    }
  }
  function agentFocus(session) {
    if (!session || agentGoTo.running) return false
    if (!AgentModel.hasFocusHint(session)) return false
    agentGoTo.session = session
    agentGoTo.running = true
    return true
  }

  Loader {
    id: notifyLoader
    active: root.notificationsLive && !root._notifyBounce
    onActiveChanged: if (active) setSource(Qt.resolvedUrl("NotificationService.qml"), { island: root })
      else setSource("")
    Component.onCompleted: if (active) setSource(Qt.resolvedUrl("NotificationService.qml"), { island: root })
  }

  Connections {
    target: root.notify
    ignoreUnknownSignals: true
    function onDoNotDisturbChanged() {
      Quickshell.execDetached(["omarchy-shell", "-q", "omarchy.indicators", "refresh"])
    }
  }

  onPageChanged: {
    // Another page ends the keyboard mode, which only walks notifications.
    if (keyboardMode && page !== "notifications") stopKeyboard(false)
    refreshIconsForSettings()
  }

  function notifyProbeOk() { _probeTries = 0 }
  // Retried twice by loading the server again; then the notifications go
  // back to Omarchy and Settings says why.
  function notifyProbeFailed() {
    if (_probeTries < 2) {
      _probeTries++
      _notifyBounce = true
      Qt.callLater(function() { root._notifyBounce = false })
      return
    }
    console.warn("island: the notification server did not answer; giving notifications back to Omarchy")
    _probeTries = 0
    notifyFailed = true
    queueStockRecovery("notifications")
  }

  // Markers survive a shell exit between disabling stock and saving ownership.
  property var stockRecoveryQueue: []
  function queueStockRecovery(key) {
    if (!stockRecoveryQueue.includes(key)) stockRecoveryQueue = stockRecoveryQueue.concat(key)
    stockRecovery.restart()
  }
  function recoverStock(key) {
    if (key === "notifications" && notifyFailed) return setNotifications("off")
    var disabled = key === "osd" ? omarchyOsdDisabled : omarchyNotificationsDisabled
    if (!disabled) return writeMarker(key, false)
    var wanted = key === "osd" ? osdEnabled : notificationsEnabled
    return wanted || setTakeover(key, false)
  }
  Timer {
    id: stockRecovery
    interval: 100
    onTriggered: {
      if (root.stockRecoveryQueue.length === 0) return
      if (!root.takeoverBusy() && root.recoverStock(root.stockRecoveryQueue[0]))
        root.stockRecoveryQueue = root.stockRecoveryQueue.slice(1)
      if (root.stockRecoveryQueue.length > 0) restart()
    }
  }
  function writeMarker(key, on, done) {
    var marker = agendaDir + "/" + key + ".takeover"
    return runThen(on
      ? ["sh", "-c", 'mkdir -p "$1" && : > "$2"', "sh", agendaDir, marker]
      : ["rm", "-f", marker], done)
  }
  // Teardown can mean restart, removal or disabling Notch. A detached
  // check distinguishes them after the host finishes writing shell.json.
  readonly property string giveBackScript: '
    sleep 3
    cfg="$HOME/.config/omarchy/shell.json"; id=$1; state=$2; shift 2
    active=$(jq --arg id "$id" \'((.disabledPlugins // []) | index($id) == null)
      and ([.plugins[]?, (.bar.layout // {} | .[]? | arrays | .[])]
      | any(if type == "object" then .id == $id else . == $id end))\' "$cfg" 2>/dev/null) || exit 0
    [ "$active" = false ] || exit 0
    for key in notifications osd; do
      marker="$state/$key.takeover"
      case " $* " in
        *" $key "*) ;;
        *) [ -e "$marker" ] || continue ;;
      esac
      if omarchy plugin enable "omarchy.$key" >/dev/null 2>&1; then
        rm -f -- "$marker"
      fi
    done
  '
  Component.onDestruction: {
    var giveBack = []
    if (osdEnabled) giveBack.push("osd")
    if (notificationsEnabled) giveBack.push("notifications")
    Quickshell.execDetached(["sh", "-c", giveBackScript, "sh", pluginId, agendaDir].concat(giveBack))
  }
  Process {
    id: notificationMarkerCheck
    command: ["test", "-e", root.agendaDir + "/notifications.takeover"]
    onExited: code => { if (code === 0) root.queueStockRecovery("notifications") }
  }
  Process {
    id: osdMarkerCheck
    command: ["test", "-e", root.agendaDir + "/osd.takeover"]
    onExited: code => { if (code === 0) root.queueStockRecovery("osd") }
  }

  // The same IPC Omarchy's notifications plugin answers (names, arguments
  // and replies), so its menu, scripts and keybindings keep working.
  IpcHandler {
    target: "notifications"
    enabled: root.notificationsLive && !!root.notify
    function ping(): string { return "ok" }
    function isDnd(): string { return root.notify && root.notify.doNotDisturb ? "on" : "off" }
    function toggleDnd(): string { root.toggleDoNotDisturb(); return isDnd() }
    function setDnd(value: string): string {
      var v = String(value || "").toLowerCase()
      if (root.notify) root.notify.setDnd(v === "true" || v === "1" || v === "on" || v === "yes")
      return isDnd()
    }
    function act(): string { return root.notify && root.notify.actOnNewest() ? "ok" : "none" }
    function dismissOne(): string {
      var key = root.notify ? root.notify.newestLive() : ""
      return key && root.notify.dismiss(key) ? "ok" : "none"
    }
    function dismissAll(): string { if (root.notify) root.notify.dismissAll(); return "ok" }
    function invokeLast(): string {
      var key = root.notify ? root.notify.newestLive() : ""
      return key && root.notify.activate(key) ? "ok" : "none"
    }
    function invokeAction(n: int): string { return root.notify && root.notify.invokeNth(n) ? "ok" : "none" }
    // The island opens on its notifications and takes the keyboard; again
    // gives it back.
    function keyboard(): string {
      if (root.keyboardMode) { root.stopKeyboard(true); return "off" }
      return root.startKeyboard() ? "on" : "none"
    }
    function showHistory(): string {
      root.notificationHistoryView = true
      root.showPage("notifications")
      root.pinned = true
      return "ok"
    }
    function dismiss(summary: string): string {
      var needle = String(summary || "")
      return needle && root.notify && root.notify.dismissMatching(needle) > 0 ? "ok" : "none"
    }
    function count(): string { return String(root.notify ? root.notify.liveCount : 0) }
    function expand(): string {
      var open = root.pinned && root.page === "notifications"
      if (open) root.pinned = false
      else { root.showPage("notifications"); root.pinned = true }
      return open ? "collapsed" : "expanded"
    }
    function probe(): string {
      var n = root.notify
      return JSON.stringify({ server: "simayon.notch", toasts: n ? n.liveCount : 0,
        doNotDisturb: !!n && n.doNotDisturb, expanded: root.pinned && root.page === "notifications",
        keyboardMode: root.keyboardMode, keyboardKey: root.keyboardKey, unread: n ? n.unread : 0,
        history: n ? n.historyRows.length : 0, bound: !!n && n.bound })
    }
  }

  // ------------------------------------------------------------- battery

  // Power changes update the resting gauge; only critical battery opens a peek.
  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: batteryEnabled && !!battery && battery.isPresent && battery.isLaptopBattery
  readonly property int batteryLevel: hasBattery ? Math.round(battery.percentage * 100) : -1
  readonly property bool charging: hasBattery && !UPower.onBattery
  property string batteryNote: ""
  property bool _lowWarned: false
  readonly property int criticalBatteryPercent: cfg.criticalBatteryPercent
  property bool _criticalWarned: false
  property int _batteryCycle: 0
  // UPower fills in its state just after startup; that isn't news.
  property bool _batteryReady: false
  Timer {
    interval: 3000
    running: true
    onTriggered: { root._batteryReady = true; root.checkBatteryWarnings() }
  }

  onChargingChanged: {
    if (!hasBattery) return
    if (charging) {
      if (centerCueKind === "batteryCritical" || centerCueKind === "batteryLow") dismissCue()
      _lowWarned = false
      _criticalWarned = false
      _batteryCycle++
    }
    if (!charging) checkBatteryWarnings()
  }
  // A single in-place low warning, then a peek at the critical threshold.
  onBatteryLevelChanged: checkBatteryWarnings()
  onCriticalBatteryPercentChanged: checkBatteryWarnings()
  function checkBatteryWarnings() {
    if (!_batteryReady || !hasBattery || charging || batteryLevel < 0) return
    if (batteryLevel <= criticalBatteryPercent) {
      if (_criticalWarned) return
      _criticalWarned = true
      _lowWarned = true
      batteryNote = "batteryLow"
      peek("batteryCritical", 1350, "battery:" + _batteryCycle)
    } else if (batteryLevel <= 20 && !_lowWarned) {
      _lowWarned = true
      if (cfg.floating || (cfg.cornerMode && cfg.statusStrip && cfg.cornerDroplet))
        showCenterCue("batteryLow", 1000)
    }
  }

  // ------------------------------------------------------------- visibility

  // Closed island: "off", "notch", "hour", "day" or "battery" (see IslandIdle.js).
  readonly property string idleNotch: cfg.idleNotch
  // Something already occupies the spot under the clock (or should): the
  // hour thread gives way to it. Music doesn't count, it isn't shown there.
  readonly property bool idleBusy: IslandIdle.busy({
    unread: notificationsLive && cfg.notifyBadge && unread > 0,
    mic: micInUse, camera: cameraInUse,
    agent: cfg.agentDot && agentsWaiting,
    timer: timerActive })
  // One single-shot timer, only while a clock thread can be seen on some
  // screen: per minute for "hour", per quarter hour for "day". "notch", "off"
  // and "battery" run nothing (the battery thread follows batteryLevel).
  readonly property bool idleTicking: (idleNotch === "hour" || idleNotch === "day")
    && !isOpen && !peeking && !idleBusy && !barHidden
  // The local clock the thread was last drawn for; -1 while it isn't ticking.
  property int hourMinute: -1
  property int dayMinute: -1
  Timer {
    id: idleTick
    repeat: false
    // The next tick is computed in epoch ms ("hour", like Omarchy's WallClock)
    // or from the local clock ("day", so it lands on :00 :15 :30 :45), plus
    // 20 ms; either way it is always ahead, so it can't loop.
    function arm() {
      var d = new Date()
      root.hourMinute = d.getMinutes()
      root.dayMinute = d.getHours() * 60 + d.getMinutes()
      interval = (root.idleNotch === "day"
        ? IslandIdle.msUntilNextQuarter(d.getMinutes(), d.getSeconds(), d.getMilliseconds())
        : IslandIdle.msUntilNextMinute(d.getTime())) + 20
      restart()
    }
    onTriggered: arm()
  }
  onIdleTickingChanged: {
    if (idleTicking) idleTick.arm()
    else {
      idleTick.stop()
      hourMinute = -1
      dayMinute = -1
    }
  }
  // Switching between "hour" and "day" keeps ticking: re-arm for the new step.
  onIdleNotchChanged: if (idleTicking) idleTick.arm()
  // 0..1 the closed-island thread is drawn at (see IslandIdle.look for when).
  readonly property real idleFraction: idleNotch === "hour" ? IslandIdle.fractionOfMinute(hourMinute)
    : idleNotch === "day" ? IslandIdle.fractionOfDay(dayMinute)
    : idleNotch === "battery" ? IslandIdle.fractionOfBattery(batteryLevel) : 0
  readonly property bool idleLow: idleNotch === "battery" && IslandIdle.batteryLow(batteryLevel, charging)

  // ------------------------------------------------------------- idle icon

  // The icon in the notch (idleNotch "icon"): a built-in glyph, or a .svg or
  // .png of the user's from iconDir. Nothing below runs with another look,
  // except the folder listing when Settings opens.
  readonly property string iconDir: Quickshell.env("HOME") + "/.config/omarchy/island/icons"
  readonly property bool iconWanted: idleNotch === "icon"
  // { builtin } | { file } | null (anything else is a plain notch).
  readonly property var iconRes: IslandIcons.resolve(cfg.idleIcon)
  readonly property string iconBuiltin: iconRes && iconRes.builtin ? iconRes.builtin : ""
  readonly property string iconFileName: iconRes && iconRes.file ? iconRes.file : ""
  // Safe names found in iconDir the last time it was listed.
  property var iconFiles: []
  // The file that passed its checks, and whether it paints with one colour.
  property string iconOkName: ""
  property bool iconMono: false
  readonly property bool iconAvailable: iconBuiltin !== "" || (iconFileName !== "" && iconOkName === iconFileName)
  readonly property bool iconTinted: IslandIcons.tinted(cfg.idleIconTint, iconRes, iconMono)
  readonly property string iconUrl: iconFileName !== "" && iconOkName === iconFileName
    ? NotificationSecurity.localImageUrl(iconDir + "/" + iconFileName) : ""

  function refreshIcons() { if (!iconList.running) iconList.running = true }
  function refreshIconsForSettings() { if (isOpen && page === "settings") refreshIcons() }
  onIconWantedChanged: if (iconWanted) refreshIcons()
  // A named file that was not in the last listing: look again.
  onIconFileNameChanged: if (iconWanted && iconFileName !== "" && iconFiles.indexOf(iconFileName) === -1) refreshIcons()

  Process {
    id: iconList
    command: ["find", "-L", root.iconDir, "-maxdepth", "1", "-type", "f",
      "(", "-iname", "*.svg", "-o", "-iname", "*.png", ")", "-printf", "%f\t%s\n"]
    // A missing folder is not an error: the listing is just empty.
    stderr: StdioCollector {}
    stdout: StdioCollector {
      onStreamFinished: root.iconFiles = IslandIcons.parseListing(text)
    }
  }

  // The chosen file is read once, only when it was listed (so never before
  // the folder was looked at: with another look, until Settings opens). PNG: signature and
  // size; SVG: an <svg> root without scripts, and whether it is one colour.
  FileView {
    id: iconFile
    readonly property string name: root.iconFiles.indexOf(root.iconFileName) !== -1 ? root.iconFileName : ""
    path: name !== "" ? root.iconDir + "/" + name : ""
    printErrors: false
    onNameChanged: root.iconOkName = ""
    onLoaded: {
      var ok = false, mono = false
      try {
        if (/\.png$/i.test(name)) {
          ok = IslandIcons.inspectPng(new Uint8Array(data())).ok
        } else {
          var info = IslandIcons.inspectSvg(text())
          ok = info.ok
          mono = info.mono
        }
      } catch (e) { }
      if (!ok) console.warn("island: icon " + name + " is not a usable image; showing the plain notch")
      root.iconMono = mono
      root.iconOkName = ok ? name : ""
    }
    onLoadFailed: root.iconOkName = ""
  }
  // A listing after the file was already read (Settings opened again) reads
  // it again, so an edited file is picked up.
  onIconFilesChanged: if (iconFile.name !== "") iconFile.reload()

  // The glance: now and then the icon looks to the side. One timer for every
  // screen, running only while the notch icon is visible and may move.
  readonly property bool motionActive: IslandIdle.motionActive({
    motion: cfg.idleMotion, animations: animate, look: idleNotch, hasIcon: iconAvailable,
    mode: isOpen ? "open" : (peeking ? "peek" : "closed"), barHidden: barHidden })
  signal idleGlance()
  property real _lastGlance: 0
  Timer {
    id: glanceTick
    repeat: false
    function arm() { interval = IslandIdle.glanceInterval(Math.random()); restart() }
    onTriggered: { root.fireGlance(); arm() }
  }
  function fireGlance() { _lastGlance = Date.now(); idleGlance() }
  // Something happened (new unread, new track, an agent waiting): glance now,
  // unless one just did.
  // The event usually opens a peek a moment later, which hides the icon: so
  // the glance waits a little, and if the icon is hidden by then, until it is back.
  property bool _nudgePending: false
  function nudge() {
    if (idleNotch !== "icon" || !cfg.idleMotion || !animate || peeking || cueQuiet || cueState.active) return
    _nudgePending = true
    pendingGlance.interval = 1500
    pendingGlance.restart()
  }
  Timer {
    id: pendingGlance
    onTriggered: {
      if (!root.motionActive || !root._nudgePending) return
      root._nudgePending = false
      if (root.peeking || root.cueQuiet || root.cueState.active) return
      if (!IslandIdle.canNudge(root._lastGlance, Date.now())) return
      root.fireGlance()
      glanceTick.arm()
    }
  }
  onMotionActiveChanged: {
    if (motionActive) {
      glanceTick.arm()
      if (_nudgePending) { pendingGlance.interval = 600; pendingGlance.restart() }
    } else { glanceTick.stop(); pendingGlance.stop() }
  }
  property int _lastUnread: 0
  // The history loading at startup is not news.
  readonly property real _startedAt: Date.now()
  onUnreadChanged: {
    if (unread > _lastUnread && Date.now() - _startedAt > 5000) nudge()
    _lastUnread = unread
  }
  onAgentsWaitingChanged: if (agentsWaiting) nudge()

  // All transient UI is owned by one record; 0 stays until its owner closes it.
  property int actionHovers: 0
  function offerCue(channel, reason, ms, eventId, payload) {
    if (captureDemo && (reason === "notification" || reason === "downloadComplete")) return false
    var offer = CuePolicy.offer(cueState, {
      channel: channel, reason: reason || "", kind: CuePolicy.kindForReason(reason, payload),
      id: eventId || "", payload: payload ?? null,
      duration: ms === undefined ? peekDuration : ms, quiet: cueQuiet && !(captureDemo && reason === "ipc")
    }, Date.now())
    var shown = offer.result === "accepted" || offer.result === "refreshed"
    if (shown && channel === "peek" && !peeking) refreshAnchors()
    cueState = offer.state
    if (!shown) return false
    pendingGlance.stop()
    _nudgePending = false
    return true
  }
  function peek(reason, ms, eventId, payload) {
    if (!mediaEnabled && (reason === "track" || reason === "lyrics" || (reason === "ipc" && !timerActive))) return false
    return offerCue("peek", reason, ms, eventId, payload)
  }
  function showCenterCue(reason, ms, eventId, payload) {
    return offerCue("center", reason, ms, eventId, payload)
  }
  function dismissCue() { cueState = CuePolicy.clear(cueState) }
  function dismissPeek(reason) {
    if (activeCue?.channel === "peek" && (!reason || activeCue.reason === reason)) dismissCue()
  }
  function armCueTimer() {
    cueTimer.stop()
    if (!activeCue || activeCue.until === Infinity) return
    cueTimer.interval = Math.max(1, Math.ceil(activeCue.until - Date.now()))
    cueTimer.restart()
  }

  Timer {
    id: cueTimer
    onTriggered: {
      var next = CuePolicy.expire(root.cueState, Date.now(), root.actionHovers > 0)
      if (next === root.cueState) root.armCueTimer()
      else root.cueState = next
    }
  }

  IpcHandler {
    target: "island"
    function toggle(): string { root.pinned = !root.pinned; return root.pinned ? "open" : "closed" }
    function open(): string { root.pinned = true; return "ok" }
    function close(): string { root.closePanel(); return "ok" }
    function peek(): string { root.peek("ipc"); return "ok" }
    // Opens the island and takes the keyboard to walk it with Tab; again
    // (or Esc) lets go and closes it. "off" when the setting is off.
    function keyboard(): string {
      if (root.keyboardGrab) { root.pinned = false; return "closed" }
      return root.grabKeyboard() ? "open" : "off"
    }
    function timer(): string { root.toggleTimer(); return root.timerRunning ? "running" : "paused" }
    function focus(minutes: int): string {
      return root.setFocusMinutes(minutes) ? String(root.focusMinutes) : "busy"
    }
    function state(): string {
      return JSON.stringify({ pinned: root.pinned, peeking: root.peeking, playing: root.playing,
        mediaEnabled: root.mediaEnabled, hasMedia: root.hasMedia,
        idleNotch: root.idleNotch, idleIcon: root.cfg.idleIcon, idleMotion: root.cfg.idleMotion, hourMinute: root.hourMinute, dayMinute: root.dayMinute,
        idleFraction: Math.round(root.idleFraction * 1000) / 1000,
        title: root.title, position: Math.round(root.position), length: Math.round(root.length),
        timerRunning: root.timerRunning, timerRemaining: Math.ceil(focusTimer.remainingAt(Date.now()) / 1000),
        timerPhase: root.timerPhase, timerRounds: root.timerRounds,
        focusMinutes: root.focusMinutes, lang: root.lang, page: root.page, osd: root.osdEnabled, osdLive: root.osdLive,
        battery: root.batteryLevel, charging: root.charging,
        notifications: root.notificationsLive ? "island" : (root.notificationsStandby ? "standby" : "off"),
        unread: root.unread, dnd: root.doNotDisturb, keyboard: root.keyboardGrab,
        mic: root.micInUse ? root.micApps : [], camera: root.cameraInUse ? root.cameraApps : [],
        agents: root.cfg.agents ? AgentModel.listing(root.agentSessions, false) : [], agentsWaiting: root.agentsWaiting,
        lyrics: root.lyricsEnabled ? root.lyricsState : "off", lyric: root.lyricLine })
    }
    function testFocus(): string { return root.startFocusTest() ? "started" : "busy" }
    function resetFocusTest(): string {
      if (!root.timerTest) return "not-testing"
      root.resetTimer()
      return "reset"
    }
    function controlLevels(): string {
      return JSON.stringify({ volume: root.levels.volume, brightness: root.levels.brightness })
    }
    function ping(): string { return "ok" }
    function captureStart(token: string): string { return root.startCaptureDemo(token) ? token : "unavailable" }
    function captureStatus(): string { return root.notify?.bound ? root.captureToken || "off" : "off" }
    function captureStop(token: string): string {
      if (!root.captureDemo || root.captureToken !== token) return "off"
      root.stopCaptureDemo()
      return "ok"
    }

    function focusLayout(): string {
      return JSON.stringify({ source: String(Qt.resolvedUrl("Service.qml")),
        revision: "focus-hardware-feedback-1", liquidBackend: root.liquidBackend,
        refractionOptIn: root.wantsRefraction, refractionActive: root.refractionActive, refractionChecked: root.liquidBackendChecked,
        refractionGuide: preferences.item?.form.refractionGuideVisible ?? false, timerActive: root.timerActive,
        cornerActivity: root.cfg.ringActivity,
        monitor: root.cfg.monitor, monitorNames: root.monitorNames,
        monitorTargets: root.monitorTargets, panelScreen: root.panelScreen,
        worldTicking: worldTick.running, worldZoneCheckedAt: root.zoneProbeAt,
        canApplyLayout: root.canApplyLayout, centerCue: root.centerCueKind, activeDownloads: root.activeDownloads,
        windows: islandWindows.instances.map(window => window.focusLayout()) })
    }
    // Opens the island on one of its pages: home, focus, calendar,
    // notifications (when the island shows them), settings.
    function page(name: string): string {
      // "settings" opens the window; "settings:look" opens it on that section.
      if (name === "settings" || name.indexOf("settings:") === 0) {
        var wanted = name.indexOf(":") > 0 ? name.slice(name.indexOf(":") + 1) : ""
        if (wanted !== "" && IslandSettings.SECTIONS.indexOf(wanted) === -1) return "invalid"
        root.refreshIcons()
        root.settingsStart = wanted || IslandSettings.DEFAULT_SECTION
        preferences.active = true
        if (preferences.item && wanted !== "") preferences.item.form.navigate(wanted)
        return "ok"
      }
      if (!root.showPage(name)) return "invalid"
      root.pinned = true
      return "ok"
    }
    // Takes Omarchy's notifications ("island") or gives them back ("off"),
    // the same as the switch in Settings › System.
    function notifications(mode: string): string {
      if (mode !== "island" && mode !== "off") return "invalid"
      return root.setNotifications(mode) ? "ok" : "busy"
    }
    // Where to hang from on a screen, along the bar, for bars that can't
    // reach the service directly. A length of 0 forgets it.
    function anchor(screen: string, center: int, length: int): string {
      if (length <= 0) { root.clearAnchor(screen); return "ok" }
      return root.setAnchor(screen, center, length, "ipc") ? "ok" : "invalid"
    }
    // Adds an event to the island's agenda: date YYYY-MM-DD, time HH:MM or
    // "" for all day.
    function event(date: string, time: string, title: string): string {
      var ev = root.addEvent({ date: date, time: time, title: title, repeat: "none", remind: null })
      return ev ? ev.id : "invalid"
    }
    function events(date: string): string {
      return JSON.stringify(root.eventsOn(date || AgendaModel.isoDate(new Date())))
    }
    function anchors(): string { return JSON.stringify({ position: root.barPosition, anchors: root.anchorMap, sides: root.sideMap }) }
    // What an AI agent is doing: state working, waiting, done, error or idle
    // (end drops it). Answers ok, invalid or off (the setting is off).
    function agent(name: string, state: string): string {
      return root.agentUpdate({ agent: name, state: state })
    }
    function agentSession(name: string, id: string, state: string, cwd: string, message: string): string {
      return root.agentUpdate({ agent: name, id: id, state: state, cwd: cwd, message: message })
    }
    // The window an agent's session runs in, to raise it from the island.
    function agentWindow(name: string, id: string, pid: string, address: string): string {
      return root.agentWindow(name, id, pid, address)
    }
    // Forgets one session, every session of an agent (id ""), or all (name "").
    function agentClear(name: string, id: string): string { return root.agentClear(name, id) }
    // One JSON object { agent, id, state, cwd, message, pid, address }, up to
    // 4 KiB; what scripts/agent-hook.sh sends.
    function agentJson(payload: string): string {
      var f = AgentModel.parseJson(payload)
      return f ? root.agentUpdate(f) : "invalid"
    }
    // The same payload in a file under $XDG_RUNTIME_DIR/island-agent/, which
    // is read and deleted; what scripts/agent-hook.sh uses so notification
    // text never appears in a command line.
    function agentFile(path: string): string { return root.readAgentFile(path) }
    function agents(): string {
      return JSON.stringify(root.cfg.agents ? AgentModel.listing(root.agentSessions, true) : [])
    }
  }

  Variants {
    id: islandWindows
    model: root.notchScreens
    IslandWindow {
      required property var modelData
      screen: modelData
      island: root
    }
  }
}
