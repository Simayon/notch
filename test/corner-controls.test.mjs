import assert from "node:assert/strict"
import test from "node:test"
import fs from "node:fs"
import vm from "node:vm"

const qml = fs.readFileSync(new URL("../StatusStrip.qml", import.meta.url), "utf8")
const handler = qml.match(/^  function activate\(key\) \{[\s\S]*?^  \}/m)[0]

function activate(key, { hasBar = true, cornerMode = true, cornerClick = "notifications" } = {}) {
  const calls = []
  vm.runInNewContext(handler + "\nactivate(key)", {
    key, cfg: { cornerMode, cornerClick }, droplet: cornerMode, resting: true, screenName: "screen",
    chosen() {}, volumeRequested() { calls.push("slider") }, networkRequested() { calls.push("network") },
    Quickshell: { execDetached(args) { calls.push(Array.from(args)) } },
    island: { tr: key => key, isOnBar: () => hasBar, openOn: (...args) => calls.push(args) }
  })
  return calls
}

test("corner Wi-Fi opens the native panel, and never falls back to a terminal picker", () => {
  assert.deepEqual(activate("wifi"), ["network", ["omarchy-shell", "shell", "summon", "omarchy.network", ""]])
  assert.deepEqual(activate("wifi", { hasBar: false }), ["network", ["omarchy-notification-send", "wifiPanelTitle", "wifiPanelNeedsWidget"]])
})

test("corner volume requests the inline slider and leaves notification routing intact", () => {
  assert.deepEqual(activate("volume"), ["slider"])
  assert.deepEqual(activate("alerts"), [["notifications", "screen", "corner"]])
  assert.deepEqual(activate("volume", { cornerMode: false }), [["omarchy-shell", "shell", "summon", "omarchy.audio"]])
})
