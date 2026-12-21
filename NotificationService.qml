import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "NotificationModel.js" as NM
import "CuePolicy.js" as CuePolicy

// The island as the desktop's notification server. Only loaded while the
// "notifications" setting is "island" *and* Omarchy's own notifications
// plugin is disabled (Service.qml checks both), so two servers in the same
// shell never draw the same notification twice.
//
// Quickshell keeps the D-Bus name per process: Omarchy's shell has owned
// org.freedesktop.Notifications since it started, and every
// NotificationServer in it hears every notification. With Omarchy's plugin
// gone, this one is the only listener; while it is unloaded nobody would
// show anything, which is why Service.qml checks that this server really
// hears notifications (probe) and gives them back to Omarchy if it doesn't.
Item {
  id: svc

  required property var island
  readonly property var cfg: island.cfg

  // key -> live Notification. Never put these in a model: the object dies
  // with the notification and a dangling role crashes the next read.
  property var refs: ({})
  property int seed: 0
  // Every row, newest first: live ones and the closed ones kept as history.
  property var rows: []
  readonly property var liveRows: rows.filter(function(r) { return r.live })
  readonly property var historyRows: rows.filter(function(r) { return !r.live })
  readonly property int liveCount: liveRows.length
  readonly property int activeDownloads: NM.activeDownloadCount(rows)
  readonly property int unread: rows.reduce(function(n, r) { return n + (r.read ? 0 : 1) }, 0)
  readonly property var latest: rows.length > 0 ? rows[0] : null

  property bool doNotDisturb: false
  // The probe notification came back: this server really is the one in use.
  property bool bound: false

  // The glance: the row on show, how many more of the same app came in with
  // it, and the keys still waiting.
  property var current: null
  property int burst: 0
  property var queue: []

  NotificationServer {
    id: server
    keepOnReload: false
    bodySupported: true
    bodyMarkupSupported: true
    bodyHyperlinksSupported: true
    bodyImagesSupported: false
    actionsSupported: true
    imageSupported: true
    persistenceSupported: true
    inlineReplySupported: true
    onNotification: (n) => svc.handle(n)
  }

  // ---------------------------------------------------------------- arrival

  function isProbe(n) {
    var h = null
    try { h = n.hints } catch (e) { }
    return (h && h["x-island-probe"] !== undefined)
      || (String(n.appName) === "simayon.notch" && String(n.summary) === "island-probe")
  }

  function handle(n) {
    if (isProbe(n)) {
      try { n.dismiss() } catch (e) { }
      if (!bound) { bound = true; island.notifyProbeOk() }
      return
    }
    n.tracked = true
    var key = "n" + (++seed)
    refs[key] = n
    var row = NM.snapshot(n, key, Date.now())
    n.closed.connect(function() { svc.closedByServer(key) })
    n.summaryChanged.connect(function() { svc.changedSoon(key) })
    n.hintsChanged.connect(function() { svc.changedSoon(key) })
    n.actionsChanged.connect(function() { svc.changedSoon(key) })
    n.imageChanged.connect(function() { svc.changedSoon(key) })
    n.bodyChanged.connect(function() { svc.changedSoon(key) })
    publish(row, null)
    trimLive()
  }

  // Let the meter reach 100 before replacing it with one ordinary result.
  // Keep the sender's ID and actions so later replacements still resolve.
  property var finishing: ({})
  Timer {
    id: finishTimer
    interval: 50
    repeat: true
    onTriggered: {
      for (const key of Object.keys(svc.finishing)) {
        const job = svc.finishing[key]
        if (job.due > Date.now() || svc._changed[key]) continue
        delete svc.finishing[key]
        if (svc.refs[key]) svc.finish(job.row, "complete")
      }
      if (!Object.keys(svc.finishing).length) stop()
    }
  }
  function finish(row, outcome, closed) {
    delete finishing[row.key]
    dropUpdate(row.key)
    const summary = island.tr(outcome === "complete" ? "downloadComplete" : "downloadCancelled")
    const result = Object.assign({}, row, {
      outcome: outcome, hasProgress: false, summary: summary,
      body: row.body || (/^download(ing)?[.… ]*$/i.test(row.summary) ? "" : row.summary),
      actions: row.actions.filter(a => !/^(cancel|pause|resume)$/i.test(a.id) && !/^(cancel|pause|resume)$/i.test(a.text)),
      time: Date.now(), read: false
    })
    if (closed) Object.assign(result, NM.closedFields(result))
    arrive(result, closed || outcome === "complete")
    if (outcome === "complete" && !island.isOpen) {
      if (island.cfg.floating) island.showCenterCue("downloadComplete", 1500, "download:" + row.key)
      else island.peek("downloadComplete", 1500, "download:" + row.key)
    }
  }
  function publish(row, old) {
    const outcome = NM.downloadResult(row, old)
    if (outcome === "complete" || outcome === "cancelled") {
      if (!old && !row.hasProgress) {
        const prior = NM.matchingDownload(rows.map(r => updates[r.key] || r), row)
        if (prior) dismiss(prior)
      }
      if (outcome === "complete" && row.hasProgress && row.progress === 100 && !old?.outcome) {
        finishing[row.key] = { row: row, due: finishing[row.key]?.due ?? Date.now() + 260 }
        if (!finishTimer.running) finishTimer.start()
      } else {
        finish(row, outcome)
        return
      }
    } else {
      delete finishing[row.key]
      if (outcome === "stopped") row.hasProgress = false
    }
    if (old?.hasProgress && row.hasProgress && row.progress < 100) {
      row.time = old.time
      row.read = old.read
      updates = Object.assign({}, updates, { [row.key]: row })
      if (current?.key === row.key) {
        current = row
        island.peek("notification", NM.peekFor(row, cfg.notifyPeekDuration))
      } else if (!current && !island.isOpen && !row.read
                 && !island.cueQuiet) enqueue(row)
      return
    }
    dropUpdate(row.key)
    arrive(row)
  }

  function arrive(row, suppressGlance) {
    delete seen[row.key]
    var next = [row]
    for (var i = 0; i < rows.length; i++) if (rows[i].key !== row.key) next.push(rows[i])
    setRows(next)
    if (!suppressGlance && !island.cueQuiet && !island.isOpen) enqueue(row)
  }

  // Too many still open: the oldest are expired, as the spec allows.
  function trimLive() {
    var live = liveRows
    for (var i = NM.LIVE_LIMIT; i < live.length; i++) release(live[i].key, "expire")
  }

  // A sender replacing its notification (same id) changes the object in
  // place; both summary and body usually change, so wait for both.
  property var _changed: ({})
  function changedSoon(key) { _changed[key] = true; if (!changeTimer.running) changeTimer.start() }
  Timer {
    id: changeTimer
    interval: 60
    onTriggered: {
      var keys = Object.keys(svc._changed)
      svc._changed = ({})
      for (var i = 0; i < keys.length; i++) {
        var n = svc.refs[keys[i]]
        var old = svc.rowFor(keys[i])
        if (!n || !old) continue
        var fresh = NM.refreshed(old, NM.snapshot(n, keys[i], Date.now()))
        svc.publish(fresh, old)
      }
    }
  }

  // ---------------------------------------------------------------- rows

  property var updates: ({})
  function dropUpdate(key) {
    if (!updates[key]) return
    delete updates[key]
    updatesChanged()
  }
  function rowFor(key) {
    for (var i = 0; i < rows.length; i++) if (rows[i].key === key) return rows[i]
    return null
  }
  function setRows(next) {
    rows = NM.prune(next, cfg.notifyHistoryLimit, Date.now())
    saveSoon()
  }
  function patch(key, fields) {
    var next = rows.map(function(r) {
      if (r.key !== key) return r
      var c = Object.assign({}, r)
      for (var f in fields) c[f] = fields[f]
      return c
    })
    setRows(next)
  }

  // Keep expired or sender-closed rows unless the user removed them.
  function closedByServer(key) {
    var sender = refs[key]
    if (!sender) return
    var previous = rowFor(key)
    var pending = finishing[key]?.row
    var fresh = null
    if (previous && _changed[key]) {
      // A final replacement can arrive before the 60 ms update batch runs.
      try { fresh = NM.refreshed(previous, NM.snapshot(sender, key, Date.now())) } catch (_) {}
    }
    delete _changed[key]
    delete finishing[key]
    var lastUpdate = updates[key]
    dropUpdate(key)
    delete refs[key]
    queue = queue.filter(k => k !== key)
    if (current && current.key === key) island.dismissPeek("notification")
    if (!previous || !previous.live) return // Explicit inbox action already handled the row.
    var closed = NM.closingDownload(previous, pending, fresh)
    if (closed.outcome === "complete" || closed.outcome === "cancelled") {
      finish(closed.row, closed.outcome, true)
      return
    }
    var snapshot = fresh || lastUpdate || previous
    patch(key, Object.assign(NM.closedFields(snapshot), {
      progress: snapshot.progress, body: snapshot.body,
      hasProgress: closed.outcome !== "stopped" && snapshot.hasProgress
    }))
  }

  function release(key, how) {
    var n = refs[key]
    if (!n) return false
    try {
      if (how === "expire") n.expire()
      else n.dismiss()
    } catch (e) { }
    closedByServer(key)
    return true
  }

  // ---------------------------------------------------------------- actions

  // Remove rows in one model change before dismissing: a sender can
  // signal that the notification has closed synchronously.
  function dismissRows(matches) {
    const gone = rows.filter(matches)
    if (!gone.length) return 0
    const keys = new Set(gone.map(row => row.key))
    for (const key of keys) delete seen[key]
    setRows(rows.filter(row => !keys.has(row.key)))
    for (const row of gone) if (row.live) release(row.key, "dismiss")
    return gone.length
  }
  function dismiss(key) { return dismissRows(r => r.key === key) > 0 }
  function clearInbox(archive) {
    const active = liveRows
    if (!active.length) return 0
    for (const row of active) delete seen[row.key]
    // Commit the new model before a synchronous sender close callback.
    const latest = rows.map(row => row.live ? (updates[row.key] || row) : row)
    setRows(NM.afterInboxAction(latest, archive))
    for (const row of active) release(row.key, "dismiss")
    return active.length
  }
  function dismissAll() { return clearInbox(true) }
  function dismissGroup(groupKey) { dismissRows(r => r.live && NM.groupKey(r) === groupKey) }
  function dismissMatching(needle) { return dismissRows(r => r.live && r.summary.indexOf(needle) !== -1) }
  function clearHistory() { setRows(liveRows) }
  // Batch read receipts when leaving the list. Replacing the rows during a
  // scroll would rebuild the delegates and interrupt inline replies.
  property var seen: ({})
  function finishReading() {
    const keys = seen
    seen = ({})
    if (!Object.keys(keys).length) return
    setRows(rows.map(r => !r.read && keys[r.key] ? Object.assign({}, r, { read: true }) : r))
  }
  readonly property bool reading: !island.captureDemo && island.isOpen && island.page === "notifications"
  onReadingChanged: if (!reading) finishReading()

  function markAllRead() { return clearInbox(false) }

  // Click on a notification: the sender's command (omarchy-exec-argv), its
  // default action, or else the sender itself: its window, its site or the
  // link in it (NM.clickTarget, once the window list is in).
  function activate(key) {
    var r = rowFor(key)
    if (!r) return false
    var n = refs[key]
    var done = false
    if (r.live && r.execArgv) { Quickshell.execDetached(r.execArgv); done = true }
    else if (r.live && r.hasDefault && n) {
      var list = n.actions || []
      for (var i = 0; i < list.length; i++) if (list[i].identifier === "default") { list[i].invoke(); done = true; break }
    }
    if (!done) {
      if (!NM.mayHaveTarget(r)) return false
      goTo.row = r
      goTo.running = true
    }
    patch(key, { read: true })
    if (r.live && !r.resident) release(key, "dismiss")
    island.pinned = false
    return true
  }
  Process {
    id: goTo
    property var row: null
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        var target = NM.clickTarget(goTo.row, NM.parseClients(text))
        goTo.row = null
        if (!target) return
        // Both come out of NM checked: an address is 0x + hex, a URL http(s).
        if (target.focus) Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + target.focus + '" })'])
        else if (target.open) Qt.openUrlExternally(target.open)
      }
    }
  }
  function invoke(key, actionId) {
    var n = refs[key]
    if (!n) return false
    var list = n.actions || []
    for (var i = 0; i < list.length; i++) {
      if (list[i].identifier !== actionId) continue
      var resident = n.resident === true
      patch(key, { read: true })
      list[i].invoke()
      if (!resident) closedByServer(key)
      return true
    }
    return false
  }
  function reply(key, text) {
    var n = refs[key]
    var t = String(text || "").trim()
    if (!n || t === "" || typeof n.sendInlineReply !== "function") return false
    patch(key, { read: true })
    n.sendInlineReply(t)
    return true
  }
  function openLink(key) {
    var r = rowFor(key)
    if (!r || !r.link) return false
    Qt.openUrlExternally(r.link)
    patch(key, { read: true })
    island.pinned = false
    return true
  }

  // A one-time code goes to the clipboard marked sensitive (clipboard
  // managers leave it out of their history) and is cleared after a minute if
  // it is still what's there. Only codes the row really offers are copied.
  property string secretHeld: ""
  function copyCode(key, value) {
    var r = rowFor(key)
    var v = String(value || "")
    if (!r || !r.live || !r.codes || r.codes.indexOf(v) < 0) return false
    Quickshell.execDetached(["wl-copy", "--sensitive", "--", v])
    secretHeld = v
    secretLife.restart()
    patch(key, { read: true })
    return true
  }
  Timer {
    id: secretLife
    interval: 60000
    onTriggered: if (!clipReader.running) clipReader.running = true
  }
  Process {
    id: clipReader
    command: ["wl-paste", "--no-newline"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (svc.secretHeld && String(text) === svc.secretHeld) Quickshell.execDetached(["wl-copy", "--clear"])
        svc.secretHeld = ""
      }
    }
  }

  // For the IPC: the newest live one.
  function newestLive() { return liveRows.length > 0 ? liveRows[0].key : "" }
  // One button: press it; a click target: click it; otherwise dismiss.
  function actOnNewest() {
    var key = newestLive()
    if (!key) return false
    var r = rowFor(key)
    if (r.actions.length === 1) return invoke(key, r.actions[0].id)
    if (activate(key)) return true
    return dismiss(key)
  }
  function invokeNth(n) {
    var key = newestLive()
    var r = key ? rowFor(key) : null
    if (!r || n < 1 || n > r.actions.length) return false
    return invoke(key, r.actions[n - 1].id)
  }

  // ---------------------------------------------------------------- glance

  // Keep silenced notifications in the list, including those already queued.
  onDoNotDisturbChanged: {
    if (!doNotDisturb) return
    queue = []
    if (current) island.dismissPeek("notification")
  }

  function enqueue(row) {
    // Quiet focus and Do Not Disturb keep the notification in history without
    // replaying its glance when quiet mode ends.
    if (island.cueQuiet || island.centerActive && island.centerCueKind) return
    // Several from one app (or site) in a row read as one glance with a count.
    if (current && current.key === row.key && island.peekReason === "notification") {
      current = row
      island.peek("notification", NM.peekFor(row, cfg.notifyPeekDuration))
      return
    }
    queue = queue.filter(key => key !== row.key)
    if (current && current.urgency !== NM.CRITICAL
        && (row.urgency === NM.CRITICAL || (current.hasProgress && !row.hasProgress))) {
      if (!current.hasProgress || current.progress < 100) queue = queue.concat([current.key])
      current = row
      burst = 0
      island.peek("notification", NM.peekFor(row, cfg.notifyPeekDuration))
      return
    }
    if (current && current.urgency === row.urgency && !current.hasProgress && !row.hasProgress && NM.groupKey(current) === NM.groupKey(row) &&row.time - current.time < 3000 && island.peekReason === "notification") {
      burst++
      current = row
      island.peek("notification", NM.peekFor(row, cfg.notifyPeekDuration))
      return
    }
    queue = queue.concat([row.key])
    if (!current) showNext()
  }
  function showNext() {
    if (island.cueQuiet) { queue = []; current = null; return }
    while (queue.length > 0) {
      var key = queue[0]
      queue = queue.slice(1)
      var r = rowFor(key)
      if (!r || !r.live || r.read || (doNotDisturb && !NM.bypassesQuiet(r))) continue
      const candidate = updates[key] || r
      if (island.peek("notification", NM.peekFor(candidate, cfg.notifyPeekDuration))) {
        current = candidate
        burst = 0
      } else {
        // An intervening cue can win while the advance timer is running.
        // The paused queue stays in history, never in a phantom glance.
        queue = []
        current = null
      }
      return
    }
    current = null
  }
  Timer { id: nextTimer; interval: 260; onTriggered: if (!svc.island.isOpen) svc.showNext() }

  property var observedCue: null
  Connections {
    target: svc.island
    function onActiveCueChanged() {
      var next = svc.island.activeCue
      var action = CuePolicy.notificationTransition(svc.observedCue, next, svc.island.cueQuiet)
      svc.observedCue = next
      if (action === "keep") return
      if (action === "consume") {
        svc.queue = []
        nextTimer.stop()
      } else if (action === "return" && svc.current) {
        svc.queue = [svc.current.key].concat(svc.queue.filter(key => key !== svc.current.key))
      }
      svc.current = null
      if (action === "advance" && svc.queue.length > 0) nextTimer.restart()
    }
    // Opening the island shows everything there; nothing waits to glance.
    function onIsOpenChanged() {
      if (!svc.island.isOpen) return
      svc.queue = []
      svc.current = null
      svc.island.dismissPeek("notification")
    }
    function onCueQuietChanged() {
      if (!svc.island.cueQuiet) return
      svc.queue = []
      if (svc.current && svc.island.peekReason === "notification") {
        svc.current = null
        svc.island.dismissPeek("notification")
      }
    }
  }

  // ---------------------------------------------------------------- quiet

  // Omarchy's own Do Not Disturb file, so the state carries over between
  // the two servers and its menu and scripts read the same thing.
  readonly property string quietDir: Quickshell.env("HOME") + "/.local/state/omarchy/notifications"
  FileView {
    id: quietFile
    path: svc.quietDir + "/quiet.json"
    printErrors: false
    watchChanges: true
    atomicWrites: true
    onFileChanged: reload()
    onLoaded: {
      try { var q = JSON.parse(text()); svc.doNotDisturb = !!q && q.dnd === true } catch (e) { svc.doNotDisturb = false }
    }
    onLoadFailed: svc.doNotDisturb = false
  }
  Process {
    id: quietDirMaker
    property string body: ""
    command: ["mkdir", "-p", svc.quietDir]
    onExited: quietFile.setText(body)
  }
  function setDnd(on) {
    doNotDisturb = !!on
    // The latest press wins if the directory is still being made.
    quietDirMaker.body = JSON.stringify({ dnd: doNotDisturb }) + "\n"
    if (!quietDirMaker.running) quietDirMaker.running = true
    return doNotDisturb
  }

  // ---------------------------------------------------------------- history

  // Closed notifications in ~/.local/state/omarchy/island/notifications.json
  // (0600), at most once per short batch. Off with notifyHistory.
  readonly property string storePath: island.agendaDir + "/notifications.json"
  readonly property bool historyEnabled: cfg.notifyHistory
  property bool storeReady: false
  property bool storeLoaded: false
  property bool purgeStore: false
  property bool storeDirty: false
  FileView {
    id: storeFile
    path: svc.historyEnabled && svc.storeReady ? svc.storePath : ""
    printErrors: false
    atomicWrites: true
    onSaveFailed: if (svc.historyEnabled) svc.storeDirty = true
    onLoaded: {
      if (!svc.historyEnabled || !svc.storeReady || svc.storeLoaded) return
      const hadPendingRows = svc.rows.length > 0
      svc.storeLoaded = true
      svc.rows = NM.prune(svc.rows.concat(NM.parseStore(text(), 0)), svc.cfg.notifyHistoryLimit, Date.now())
      if (hadPendingRows || svc.storeDirty) svc.saveSoon()
    }
    onLoadFailed: {
      if (!svc.historyEnabled || !svc.storeReady || svc.storeLoaded) return
      svc.storeLoaded = true
      if (svc.rows.length || svc.storeDirty) svc.saveSoon()
    }
  }
  Timer { id: saveTimer; interval: 400; onTriggered: svc.flush() }
  function saveSoon() {
    if (!historyEnabled) return
    storeDirty = true
    // Do not reset the timer on every arrival: a busy stream still gets saved.
    if (storeLoaded && !saveTimer.running) saveTimer.start()
    else if (!storeReady) reconcileStore()
  }

  // The host's FileView atomic replace preserves the existing file mode.
  // Prepare it once at 0600; serialize a removal with setup so a stale
  // process cannot recreate the history after the setting was disabled.
  Process {
    id: storeWork
    property string action: ""
    onExited: code => {
      const actionDone = action
      if (actionDone === "remove") {
        if (code !== 0) return
        svc.purgeStore = false
      }
      if (actionDone === "prepare" && code === 0 && svc.historyEnabled && !svc.purgeStore)
        svc.storeReady = true
      if (code === 0) Qt.callLater(svc.reconcileStore)
    }
  }
  function reconcileStore() {
    if (storeWork.running) return
    if (purgeStore) {
      storeWork.action = "remove"
      storeWork.command = ["rm", "-f", storePath]
    } else {
      if (!historyEnabled || storeReady) return
      storeWork.action = "prepare"
      storeWork.command = ["sh", "-c", 'umask 077; mkdir -p "$1" && touch "$2" && chmod 600 "$2"', "sh", island.agendaDir, storePath]
    }
    storeWork.running = true
  }
  function flush(blocking) {
    if (!historyEnabled || !storeReady || !storeLoaded || (!storeDirty && !blocking)) return
    storeDirty = false
    // Reissue the latest snapshot on teardown even if the last async write
    // was already submitted but hasn't reached the file yet.
    if (blocking) storeFile.blockWrites = true
    storeFile.setText(NM.serialise(rows))
  }
  function configureStore() {
    if (!historyEnabled) {
      saveTimer.stop()
      storeDirty = false
      storeReady = false
      storeLoaded = false
      purgeStore = true
    }
    reconcileStore()
  }
  onHistoryEnabledChanged: configureStore()
  Component.onCompleted: configureStore()

  // ---------------------------------------------------------------- probe

  // A notification only this server would swallow. If it doesn't come back
  // the island isn't the one hearing them, and Service.qml hands them back
  // to Omarchy rather than leave the desktop silent.
  Timer {
    id: probeSend
    interval: 1200
    running: true
    onTriggered: {
      Quickshell.execDetached(["notify-send", "-a", "simayon.notch", "-t", "1000",
        "-h", "string:x-island-probe:1", "-h", "boolean:transient:true", "island-probe", "probe"])
      probeWait.start()
    }
  }
  Timer {
    id: probeWait
    interval: 2500
    onTriggered: if (!svc.bound) svc.island.notifyProbeFailed()
  }

  // Live ones can't outlive the server; they go to history unread.
  Component.onDestruction: {
    finishReading()
    saveTimer.stop()
    flush(true)
    var keys = Object.keys(refs)
    for (var i = 0; i < keys.length; i++) { try { refs[keys[i]].tracked = false } catch (e) { } }
  }
}
