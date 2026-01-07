#!/usr/bin/env bash
set -euo pipefail

BL="/sys/class/backlight/intel_backlight"
BR="$BL/brightness"
BP="$BL/bl_power"
MAX="$BL/max_brightness"

STATE_DIR="/run/lid-screen"
SAVED="$STATE_DIR/saved_brightness"
LOCK="$STATE_DIR/lock"
mkdir -p "$STATE_DIR"

log() { logger -t lid-screen -- "$1"; }

# Accept either:
#  - one arg: "button/lid LID0 close"
#  - multiple args: button/lid LID0 close
EVENT="$*"
ACTION="${EVENT##* }"   # last word

turn_off() {
  log "lid close -> display off; event='$EVENT'"
  cat "$BR" > "$SAVED" 2>/dev/null || true
  if [[ -w "$BP" ]]; then
    echo 4 > "$BP" 2>/dev/null || true
  else
    echo 0 > "$BR" 2>/dev/null || true
  fi
}

turn_on() {
  log "lid open -> display on; event='$EVENT'"
  if [[ -w "$BP" ]]; then echo 0 > "$BP" 2>/dev/null || true; fi
  if [[ -r "$SAVED" ]]; then
    cat "$SAVED" > "$BR" 2>/dev/null || true
    rm -f "$SAVED" 2>/dev/null || true
  else
    if [[ -r "$MAX" ]]; then
      max="$(cat "$MAX" 2>/dev/null || echo 0)"
      [[ "$max" =~ ^[0-9]+$ && "$max" -gt 0 ]] && echo $((max/2)) > "$BR" 2>/dev/null || true
    fi
  fi
}

(
  flock -n 9 || exit 0
  case "$ACTION" in
    close) turn_off ;;
    open)  turn_on ;;
    *)     log "ignore: unknown action='$ACTION'; event='$EVENT'" ;;
  esac
) 9>"$LOCK"
