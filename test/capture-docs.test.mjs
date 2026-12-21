import { strict as assert } from "node:assert"
import { spawnSync } from "node:child_process"
import { mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import path from "node:path"
import test from "node:test"
import { fileURLToPath } from "node:url"

const script = fileURLToPath(new URL("../scripts/capture-docs.sh", import.meta.url))
const history = '{"history":"private fixture"}'
const agenda = '{"events":"private fixture"}'

function capture(t, mode) {
  const dir = mkdtempSync(path.join(tmpdir(), "notch-capture-test-"))
  t.after(() => rmSync(dir, { recursive: true, force: true }))
  const bin = path.join(dir, "bin")
  const state = path.join(dir, ".local/state/omarchy/island")
  const config = path.join(dir, ".config/omarchy")
  const track = path.join(dir, "track.m4a")
  const out = path.join(dir, "out")
  for (const name of [bin, state, config]) mkdirSync(name, { recursive: true })
  writeFileSync(track, "")
  writeFileSync(path.join(state, "notifications.json"), history)
  writeFileSync(path.join(state, "events.json"), agenda)
  writeFileSync(path.join(config, "shell.json"), '{"bar":{}}')

  function stub(name, code) {
    writeFileSync(path.join(bin, name), "#!/bin/sh\n" + code + "\n", { mode: 0o755 })
  }
  for (const cmd of ["ydotool", "mpv", "sleep", "ffmpeg"]) stub(cmd, "exit 0")
  stub("omarchy", '[ "$*" = "theme current" ] && exit 0; printf "%s\\n" "$*" >>"$HOME/changes"')
  stub("hyprctl", `case "$*" in
    "monitors -j") echo '[{"name":"test"}]' ;;
    "activeworkspace -j") echo '{"id":1}' ;;
    cursorpos) echo "0, 0" ;;
    *) printf '%s\\n' "$*" >>"$HOME/changes" ;;
  esac`)
  stub("qs", `case "$6" in
    captureStart) [ "$MODE" != unsupported ] || exit 1; echo "$7" >"$HOME/token"; echo "$7" ;;
    captureStatus) cat "$HOME/token" 2>/dev/null || echo off ;;
    captureStop) rm -f -- "$HOME/token" ;;
    state) echo '{"lang":"en","pinned":true,"page":"home"}' ;;
  esac`)
  stub("grim", `[ "$MODE" != lost ] || rm -f -- "$HOME/token"
    printf 'synthetic screenshot\\n' >"$3"`)
  stub("gpu-screen-recorder", 'for last do :; done; printf "synthetic video\\n" >"$last"')
  const r = spawnSync("bash", [script, out], {
    env: { ...process.env, HOME: dir, TMPDIR: dir, PATH: bin + ":" + process.env.PATH, TRACK: track, MODE: mode },
    encoding: "utf8", timeout: 20000
  })
  assert.equal(readFileSync(path.join(state, "notifications.json"), "utf8"), history)
  assert.equal(readFileSync(path.join(state, "events.json"), "utf8"), agenda)
  assert.equal(readdirSync(dir).some(x => x.startsWith("capture-") || x === "token"), false)
  return { r, files: readdirSync(out), dir }
}

test("capture requires active preview before making desktop changes", (t) => {
  const { r, files, dir } = capture(t, "unsupported")
  assert.equal(r.status, 1, r.stderr)
  assert.match(r.stderr, /notification service active/)
  assert.deepEqual(files, [])
  assert.equal(readdirSync(dir).includes("changes"), false)
})

test("capture exports nothing if preview ends during a screenshot", (t) => {
  const { r, files } = capture(t, "lost")
  assert.equal(r.status, 1, r.stderr)
  assert.match(r.stderr, /unfinished captures were not exported/)
  assert.deepEqual(files, [])
})

test("capture exports staged media without changing either personal store", (t) => {
  const { r, files } = capture(t, "ok")
  assert.equal(r.status, 0, r.stderr)
  assert.ok(files.includes("notifications.png"))
  assert.ok(files.includes("demo.mp4"))
})
