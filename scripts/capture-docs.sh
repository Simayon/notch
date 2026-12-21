#!/bin/bash
# Captures the README pictures of the island on workspace 9, using
# synthetic notifications and agenda entries, a demo track playing
# silently, and no World page (it shows the weather location).
#
# usage: scripts/capture-docs.sh <out-dir>
# Leaves full-screen PNGs and a screen recording in <out-dir>; crop them afterwards.
# Takes about 2 minutes. Don't touch the PC while it runs. On exit (also on error or
# Ctrl+C) it leaves demo mode and restores theme, background, bar, island
# language, workspace and cursor. Use a clear workspace and review before sharing.
#
# Needs: grim, gpu-screen-recorder, ydotool (ydotoold running), ffmpeg, jq, mpv with
# the mpris script, and an audio file in $TRACK (any music you may use).
set -u
OUT=${1:?usage: $0 <out-dir>}
TRACK=${TRACK:?set TRACK to an audio file}
mkdir -p -- "$OUT" || exit 1
WS=9
MON=$(hyprctl monitors -j | jq -r '.[0].name')
IPC=(qs ipc -p /usr/share/omarchy/shell/shell.qml call)
SHELL_JSON=$HOME/.config/omarchy/shell.json

for c in grim gpu-screen-recorder ydotool ffmpeg jq mpv qs; do
  command -v $c >/dev/null || { echo "missing $c" >&2; exit 1; }
done
[[ -f $TRACK ]] || { echo "missing $TRACK" >&2; exit 1; }

# State put back at the end.
ORIG_THEME=$(omarchy theme current 2>/dev/null)
ORIG_BG=$(basename "$(readlink -f "$HOME/.local/state/omarchy/current/background")")
ORIG_BAR_BG=$(jq -r '.bar.background // "opaque"' "$SHELL_JSON")
ORIG_BAR_POS=$(jq -r '.bar.position // "top"' "$SHELL_JSON")
ORIG_WS=$(hyprctl activeworkspace -j | jq -r .id)
ORIG_CUR=$(hyprctl cursorpos)
ORIG_LANG=$(jq -r '.. | objects | select(.id? == "simayon.notch") | .language // empty' "$SHELL_JSON" | head -1)
RAW=$(mktemp -d "${TMPDIR:-/tmp}/capture-XXXXXXXXXXXX") || exit 1
TOKEN=${RAW##*/}
REC_PID=
MPV_PID=
DESKTOP_CHANGED=0

cursor_xy() { hyprctl cursorpos | tr -d ' ' | tr ',' ' '; }
move_to() { # move_to x y ms: eased move, corrected against the real position each step
  local tx=$1 ty=$2 ms=${3:-800} steps i x0 y0 cx cy px py
  read -r x0 y0 < <(cursor_xy)
  steps=$((ms / 16))
  for ((i = 1; i <= steps; i++)); do
    read -r px py < <(awk -v i=$i -v n=$steps -v x0=$x0 -v y0=$y0 -v tx=$tx -v ty=$ty 'BEGIN{
      t=i/n; e=(t<0.5)?4*t*t*t:1-((-2*t+2)^3)/2; printf "%d %d", x0+(tx-x0)*e, y0+(ty-y0)*e }')
    read -r cx cy < <(cursor_xy)
    ydotool mousemove -x $((px - cx)) -y $((py - cy)) >/dev/null 2>&1
    sleep 0.012
  done
  for i in 1 2 3; do
    read -r cx cy < <(cursor_xy)
    ((cx == tx && cy == ty)) && break
    ydotool mousemove -x $((tx - cx)) -y $((ty - cy)) >/dev/null 2>&1
    sleep 0.03
  done
}
click() { ydotool click 0xC0 >/dev/null 2>&1; }
state() { "${IPC[@]}" island state | jq -r ".$1"; }
guard_demo() {
  if [[ $("${IPC[@]}" island captureStatus 2>/dev/null) != "$TOKEN" ]]; then
    echo "Notch capture mode ended; unfinished captures were not exported." >&2
    exit 1
  fi
}
shot() {
  "${IPC[@]}" island open >/dev/null 2>&1
  sleep 1.2
  guard_demo
  grim -o "$MON" "$RAW/$1.png" || exit 1
  guard_demo
  echo "shot: $1"
}
page_shot() { "${IPC[@]}" island page "$1" >/dev/null 2>&1; shot "$2"; }

set_lang() {
  omarchy bar set simayon.notch language "\"$1\"" --json >/dev/null 2>&1
  for _ in $(seq 10); do [[ $(state lang) == "$1" ]] && return 0; sleep 0.3; done
}

restore() {
  [[ -n $REC_PID ]] && kill -INT "$REC_PID" 2>/dev/null && wait "$REC_PID" 2>/dev/null
  [[ -n $MPV_PID ]] && kill "$MPV_PID" 2>/dev/null
  "${IPC[@]}" island captureStop "$TOKEN" >/dev/null 2>&1
  if ((!DESKTOP_CHANGED)); then rm -rf -- "${RAW:?}"; return; fi
  if [[ -n $ORIG_LANG ]]; then
    omarchy bar set simayon.notch language "$(jq -n --arg v "$ORIG_LANG" '$v')" --json >/dev/null 2>&1
  else
    jq 'walk(if type == "object" and .id == "simayon.notch" then del(.language) else . end)' "$SHELL_JSON" >"$RAW/shell.json" \
      && [[ -s $RAW/shell.json ]] && cat "$RAW/shell.json" >"$SHELL_JSON"
  fi
  omarchy bar position "$ORIG_BAR_POS" >/dev/null 2>&1
  omarchy bar background "$ORIG_BAR_BG" >/dev/null 2>&1
  if [[ -n $ORIG_THEME ]]; then
    omarchy theme set "$ORIG_THEME" >/dev/null 2>&1
    sleep 1.5
    bg=$HOME/.local/state/omarchy/current/theme/backgrounds/$ORIG_BG
    [[ -f $bg ]] && omarchy theme bg set "$bg" >/dev/null 2>&1
  fi
  hyprctl dispatch "hl.dsp.focus({ workspace = \"$ORIG_WS\" })" >/dev/null
  read -r ox oy <<<"$(tr -d ' ' <<<"$ORIG_CUR" | tr ',' ' ')"
  move_to "$ox" "$oy" 300
  rm -rf -- "${RAW:?}"
  echo "restored: theme $ORIG_THEME, background $ORIG_BG, bar $ORIG_BAR_POS/$ORIG_BAR_BG, workspace $ORIG_WS, language ${ORIG_LANG:-auto}"
}
trap restore EXIT
trap 'exit 130' INT TERM

ffmpeg -loglevel error -y -i "$TRACK" -t 50 -c copy -metadata title="Limit 70" -metadata artist="Kevin MacLeod" "$RAW/track.m4a" || exit 1

if [[ $("${IPC[@]}" island captureStart "$TOKEN" 2>/dev/null) != "$TOKEN" ]]; then
  echo "Capture needs the current Notch build with its notification service active." >&2
  exit 1
fi
guard_demo
DESKTOP_CHANGED=1
hyprctl dispatch "hl.dsp.focus({ workspace = \"$WS\" })" >/dev/null
sleep 0.5
move_to 1340 640 300
omarchy bar position top >/dev/null 2>&1
omarchy bar background glassy >/dev/null 2>&1
omarchy theme set cupertino >/dev/null 2>&1
sleep 2.5
set_lang en
"${IPC[@]}" island close >/dev/null 2>&1
mpv --no-video --ao=null --no-terminal --loop-file=inf "$RAW/track.m4a" &
MPV_PID=$!
sleep 4

# --- stills (top bar) -------------------------------------------------------
"${IPC[@]}" island peek >/dev/null 2>&1; sleep 1.5
guard_demo
grim -o "$MON" "$RAW/peek.png" || exit 1
guard_demo
echo "shot: peek"
sleep 3
page_shot home home
page_shot calendar calendar
page_shot notifications notifications
page_shot settings:look settings
"${IPC[@]}" island close >/dev/null 2>&1; sleep 1

# --- recording: peek, open from the clock, walk the tabs ---------------------
"${IPC[@]}" island page home >/dev/null 2>&1; sleep 0.3; "${IPC[@]}" island close >/dev/null 2>&1; sleep 1
guard_demo
gpu-screen-recorder -w "$MON" -f 60 -fm cfr -k h264 -q very_high -cursor yes -o "$RAW/demo.mp4" >"$RAW/gsr.log" 2>&1 &
REC_PID=$!
sleep 1.5
"${IPC[@]}" island peek >/dev/null 2>&1
sleep 3.2
move_to 960 14 900; sleep 0.35; click; sleep 0.5
[[ $(state pinned) == true ]] || "${IPC[@]}" island open >/dev/null 2>&1
sleep 2.2
for tab in "calendar 1105" "notifications 1163" "settings 1192"; do
  read -r name x <<<"$tab"
  move_to "$x" 50 600; sleep 0.25; click; sleep 0.4
  [[ $(state page) == "$name" ]] || "${IPC[@]}" island page "$name" >/dev/null 2>&1
  sleep 2.2
done
move_to 1340 640 700
"${IPC[@]}" island close >/dev/null 2>&1
sleep 1.5
kill -INT "$REC_PID" 2>/dev/null; wait "$REC_PID" 2>/dev/null; REC_PID=
guard_demo
[[ -s $RAW/demo.mp4 ]] || { echo "Recording failed." >&2; exit 1; }
echo "recorded: demo.mp4"

# --- side and bottom bars ---------------------------------------------------
for pos in left bottom; do
  omarchy bar position $pos >/dev/null 2>&1; sleep 2.5
  page_shot home "bar-$pos"
  "${IPC[@]}" island close >/dev/null 2>&1; sleep 0.8
done

# If the shell restarted or demo mode expired, never publish staged media.
guard_demo
mv -- "$RAW"/*.png "$RAW/demo.mp4" "$OUT/" || exit 1
