.pragma library

// Transient cues have already been prioritized by the service. A pinned
// resting face comes back after the cue without replaying missed events.
function centerKind(preference, cue, finishCheck, downloads, unread, hasMedia, timerActive) {
  if (cue === "batteryCritical" || cue === "batteryLow") return "warning"
  if (cue === "downloadComplete" || (cue === "focusComplete" && finishCheck)) return "done"
  if (cue === "agentWaiting") return "agent"
  if (preference === "now-playing") return hasMedia ? "media" : "unread"
  if (preference === "focus-timer") return timerActive ? "timer" : "unread"
  if (preference === "unread") return "unread"
  if (downloads > 0) return "downloads"
  if (unread > 0) return "unread"
  if (timerActive) return "timer"
  return hasMedia ? "media" : "unread"
}
