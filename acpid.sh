#!/usr/bin/env bash
set -euo pipefail

LOG_FILE="/var/log/lid-screen.log"
STATE_DIR="/run/lid-screen"
LOCK_FILE="$STATE_DIR/lock"
BL="/sys/class/backlight/intel_backlight"
BRIGHTNESS="$BL/brightness"
MAX_BRIGHTNESS="$BL/max_brightness"
BL_POWER="$BL/bl_power"
SAVED="$STATE_DIR/saved_brightness"

mkdir -p "$STATE_DIR"

log() {
  local msg="$1"
  echo "$(date -Is) $msg" | tee -a "$LOG_FILE" >/dev/null
  logger -t lid-screen -- "$msg" || true
}

EVENT="${1:-}"
ACTION="$(awk '{print $3}' <<<"$EVENT" 2>/dev/null || true)"

turn_off() {
  log "lid close -> screen off (no suspend). event='$EVENT'"

  # Save current brightness (best effort)
  if [[ -r "$BRIGHTNESS" ]]; then
    cat "$BRIGHTNESS" > "$SAVED" 2>/dev/null || true
  fi

  # Prefer bl_power if writable; otherwise set brightness to 0
  if [[ -w "$BL_POWER" ]]; then
    echo 4 > "$BL_POWER" 2>/dev/null || true
  elif [[ -w "$BRIGHTNESS" ]]; then
    echo 0 > "$BRIGHTNESS" 2>/dev/null || true
  else
    log "WARNING: cannot write bl_power or brightness."
  fi
}

turn_on() {
  log "lid open -> screen on. event='$EVENT'"

  if [[ -w "$BL_POWER" ]]; then
    echo 0 > "$BL_POWER" 2>/dev/null || true
  fi

  # Restore brightness if saved; else set to half max
  if [[ -w "$BRIGHTNESS" ]]; then
    if [[ -r "$SAVED" ]]; then
      cat "$SAVED" > "$BRIGHTNESS" 2>/dev/null || true
      rm -f "$SAVED" 2>/dev/null || true
    elif [[ -r "$MAX_BRIGHTNESS" ]]; then
      max="$(cat "$MAX_BRIGHTNESS" 2>/dev/null || echo 0)"
      if [[ "$max" =~ ^[0-9]+$ && "$max" -gt 0 ]]; then
        echo $((max/2)) > "$BRIGHTNESS" 2>/dev/null || true
      fi
    fi
  fi
}

(
  flock -n 9 || exit 0
  case "$ACTION" in
    close) turn_off ;;
    open)  turn_on ;;
    *)     log "ignore unknown action. event='$EVENT'" ;;
  esac
) 9>"$LOCK_FILE"
EOF