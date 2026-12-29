#!/bin/bash
# Starts and stops one Android emulator for AmritBani's tests, with a PID file and a log, so none is left
# running by accident. Usage:
#   scripts/android-emulator.sh start <avd> [--window]   boots it (no window by default) and waits until Android is up
#   scripts/android-emulator.sh stop                     stops the one this script started
#   scripts/android-emulator.sh status
# It runs the emulator on its own port and talks only to that one (adb -s emulator-5576), never to a phone
# plugged in over USB or another emulator. Tests use: export ANDROID_SERIAL=emulator-5576
# AVDs on this Mac: ab-api37-pixel8a (Android 17), ab-api26-pixel2 (Android 8), ab-api37-tablet, ab-api37-16k.
# Never GitaVani's (gv-*), and never a phone. Sound stays off unless you pass --sound.
set -euo pipefail

SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
EMULATOR="$SDK/emulator/emulator"
PORT=5576
SERIAL="emulator-$PORT"
ADB=("$SDK/platform-tools/adb" -s "$SERIAL")
STATE_DIR="${TMPDIR:-/tmp}/amritbani-emulator"
PID_FILE="$STATE_DIR/emulator.pid"
LOG_FILE="$STATE_DIR/emulator.log"
mkdir -p "$STATE_DIR"

running_pid() {
  [[ -f "$PID_FILE" ]] || return 1
  local pid; pid=$(cat "$PID_FILE")
  # After a crash the number may belong to another program, another app's emulator included.
  ps -o command= -p "$pid" 2>/dev/null | grep -q -- "-port $PORT" && echo "$pid"
}

case "${1:-}" in
  start)
    avd="${2:?usage: android-emulator.sh start <avd> [--window]}"
    if pid=$(running_pid); then echo "already running (pid $pid); stop it first"; exit 1; fi
    flags=(-no-snapshot-save -no-boot-anim)
    [[ " $* " == *" --window "* ]] || flags+=(-no-window)
    [[ " $* " == *" --sound "* ]] || flags+=(-no-audio)
    nohup "$EMULATOR" -avd "$avd" -port "$PORT" "${flags[@]}" > "$LOG_FILE" 2>&1 &
    echo $! > "$PID_FILE"
    echo "started $avd as $SERIAL (pid $(cat "$PID_FILE")), log $LOG_FILE"
    # Up to 6 minutes for Android to finish booting. Stop early if the emulator process dies.
    for _ in $(seq 1 180); do
      if ! running_pid >/dev/null; then echo "the emulator stopped while starting; see $LOG_FILE"; rm -f "$PID_FILE"; exit 1; fi
      if [[ "$("${ADB[@]}" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]]; then
        echo "booted"; exit 0
      fi
      sleep 2
    done
    echo "did not finish booting in 6 minutes; see $LOG_FILE"; exit 1
    ;;
  stop)
    if pid=$(running_pid); then
      "${ADB[@]}" emu kill >/dev/null 2>&1 || true
      for _ in $(seq 1 30); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
      kill -0 "$pid" 2>/dev/null && kill "$pid"
      echo "stopped (pid $pid)"
    else
      echo "not running"
    fi
    rm -f "$PID_FILE"
    ;;
  status)
    if pid=$(running_pid); then echo "running as $SERIAL (pid $pid)"; else echo "not running"; fi
    ;;
  *)
    echo "usage: android-emulator.sh start <avd> [--window] | stop | status"; exit 2
    ;;
esac
