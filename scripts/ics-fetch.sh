#!/usr/bin/env bash
# Prints the calendars the island should show, for IcsModel.parse():
#   ics-fetch.sh SOURCE...
# Each SOURCE is a folder (searched for *.ics, as vdirsyncer leaves them), an
# .ics file, or an https:// (or webcal://) link such as the private iCal
# address of a Google, Outlook or iCloud calendar. The output starts with a
# loader-only timezone header, then a blank line and the untrusted calendars.
# A failed source fails the refresh so the caller keeps its previous events.
#
# Links are fetched over HTTPS only, sizes are capped, and nothing about a
# source (a link holds a secret) is printed to stderr or the log.
set -u

max_total=$((24 * 1024 * 1024))
tmp=$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/island-ics.XXXXXX") || exit 1
trap 'rm -f -- "${tmp:?}" "$tmp.feed"' EXIT

# Sources arrive in ISLAND_ICS_SOURCES (newline separated), not as arguments, so
# private calendar links never show up in the process list. Arguments still work.
if [ "$#" -eq 0 ]; then
  mapfile -t sources <<<"${ISLAND_ICS_SOURCES:-}"
  set -- "${sources[@]}"
fi
unset ISLAND_ICS_SOURCES

# Bytes still allowed in the staged calendar, including separators.
remaining() {
  local used
  used=$(stat -c %s -- "$tmp")
  echo $(( max_total > used ? max_total - used : 0 ))
}

append_file() {
  local file=$1 left bytes
  left=$(remaining)
  bytes=$(stat -c %s -- "$file") || return 1
  [ "$bytes" -lt "$left" ] || return 1
  head -c "$bytes" -- "$file" >>"$tmp" 2>/dev/null || return 1
  printf '\n' >>"$tmp"
}

for src in "$@"; do
  src="${src#"${src%%[![:space:]]*}"}"
  src="${src%"${src##*[![:space:]]}"}"
  [ -n "$src" ] || continue
  case "$src" in
    webcal://*) src="https://${src#webcal://}" ;;
  esac
  case "$src" in
    https://*)
      # The link is a secret, so it goes to curl on stdin (curl -K -), never in argv.
      esc=${src//\\/\\\\}
      esc=${esc//\"/\\\"}
      left=$(remaining)
      cap=$((left < 10000000 ? left : 10000000))
      [ "$cap" -gt 0 ] || exit 1
      if ! printf 'url = "%s"\n' "$esc" \
          | curl -K - -fsL --proto '=https' --proto-redir '=https' --max-time 25 --max-filesize "$cap" \
              -A "omarchy-island" -o "$tmp.feed" 2>/dev/null; then
        exit 1
      fi
      unset esc
      # A successful HTML/error response is not an empty calendar.
      grep -aiq '^BEGIN:VCALENDAR' "$tmp.feed" && grep -aiq '^END:VCALENDAR' "$tmp.feed" || exit 1
      append_file "$tmp.feed" || exit 1
      ;;
    http://*) exit 1 ;;  # never send private calendar links over plain HTTP
    *)
      case "$src" in "~"|"~/"*) src="$HOME${src#\~}" ;; esac
      if [ -d "$src" ]; then
        # Stream the names and propagate find or append failures.
        (set -o pipefail
          find -P "$src" -maxdepth 4 -type f -name '*.ics' -size -2M -print0 2>/dev/null \
            | while IFS= read -r -d '' file; do append_file "$file" || exit 1; done
        ) || exit 1
      elif [ -f "$src" ]; then
        append_file "$src" || exit 1
      else
        exit 1
      fi
      printf '\n' >>"$tmp"
      ;;
  esac
done

printf 'ISLAND-ICS-1\n'

# The parser uses a ±1-year event window. Include a wider range so it has
# the correct starting offset even near New Year's Day.
year=$(date +%Y 2>/dev/null) || exit 1
grep -aoE 'TZID="?[A-Za-z_][A-Za-z0-9_.+-]*(/[A-Za-z0-9_.+-]+)*' -- "$tmp" | sed 's/^TZID="\{0,1\}//' | sort -u | head -n 40 \
  | while IFS= read -r zone; do
      [ -f "/usr/share/zoneinfo/$zone" ] || continue
      case "$zone" in *..*) continue ;; esac
      offsets=$(LC_ALL=C zdump -i -c "$((year - 2)),$((year + 3))" "$zone" 2>/dev/null \
        | awk -F '\t' '$1 == "-" { printf ";%s", $3 } $1 ~ /^[0-9][0-9][0-9][0-9]-/ { printf ";%s,%s,%s", $1, $2, $3 }')
      [ -n "$offsets" ] && printf 'X-ISLAND-TZ2:%s%s\n' "$zone" "$offsets"
    done
printf '\n'
head -c "$max_total" -- "$tmp"
