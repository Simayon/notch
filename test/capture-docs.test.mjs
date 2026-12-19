import { strict as assert } from "node:assert"
import { spawnSync } from "node:child_process"
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import path from "node:path"
import test from "node:test"
import { fileURLToPath } from "node:url"

test("docs capture aborts before changing the desktop if history backup fails", (t) => {
  const dir = mkdtempSync(path.join(tmpdir(), "notch-capture-test-"))
  t.after(() => rmSync(dir, { recursive: true, force: true }))
  const bin = path.join(dir, "bin")
  const state = path.join(dir, ".local/state/omarchy/island")
  const config = path.join(dir, ".config/omarchy")
  const track = path.join(dir, "track.m4a")
  const store = path.join(state, "notifications.json")
  const changes = path.join(dir, "changes")
  for (const name of [bin, state, config]) mkdirSync(name, { recursive: true })
  writeFileSync(track, "")
  writeFileSync(store, '{"history":"test fixture that must survive"}')
  writeFileSync(path.join(config, "shell.json"), '{"bar":{}}')

  function stub(name, code) {
    writeFileSync(path.join(bin, name), "#!/bin/sh\n" + code + "\n", { mode: 0o755 })
  }
  // Every desktop command is a harmless stand-in, including on a regression.
  for (const cmd of ["grim", "gpu-screen-recorder", "ydotool", "ffmpeg", "mpv", "qs"])
    stub(cmd, 'printf "%s\\n" "$0 $*" >>"$HOME/changes"; exit 1')
  stub("sleep", "exit 0")
  stub("omarchy", '[ "$*" = "theme current" ] && exit 0; printf "%s\u005cn" "$*" >>"$HOME/changes"')
  stub("omarchy-shell", '[ "$*" = "notifications isDnd" ] && { echo off; exit 0; }; printf "%s\u005cn" "$*" >>"$HOME/changes"')
  stub("hyprctl", [
    'case "$*" in',
    '  "monitors -j") echo \'[{"name":"test"}]\' ;;',
    '  "activeworkspace -j") echo \'{"id":1}\' ;;',
    '  cursorpos) echo "0, 0" ;;',
    '  *) printf "%s\\n" "$*" >>"$HOME/changes" ;;',
    'esac'
  ].join("\n"))
  stub("cp", 'case " $* " in *" -p "*) exit 1 ;; *) printf "%s\u005cn" "$*" >>"$HOME/changes"; exit 1 ;; esac')

  const result = spawnSync("bash", [fileURLToPath(new URL("../scripts/capture-docs.sh", import.meta.url)), path.join(dir, "out")], {
    env: { ...process.env, HOME: dir, TMPDIR: dir, PATH: bin + ":" + process.env.PATH, TRACK: track },
    encoding: "utf8",
    timeout: 5000
  })
  assert.equal(result.status, 1, result.stderr)
  assert.match(result.stderr, /Could not back up notification history/)
  assert.equal(readFileSync(store, "utf8"), '{"history":"test fixture that must survive"}')
  assert.equal(existsSync(path.join(state, "events.json")), false)
  assert.equal(existsSync(changes), false)
})
