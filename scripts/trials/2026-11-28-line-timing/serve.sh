#!/bin/zsh
# Trial page server: start, stop or restart a local-only static server for the listen-along page.
# Usage: ./serve.sh start | stop | restart
# Serves this folder on http://127.0.0.1:8765 (the page is at /player/japji.html).
# PID in serve.pid, output in serve.log.
set -u
DIR="${0:A:h}"
PORT=8765
PIDFILE="$DIR/serve.pid"
LOG="$DIR/serve.log"

stop() {
  if [[ -f "$PIDFILE" ]] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    kill "$(cat "$PIDFILE")" && echo "stopped pid $(cat "$PIDFILE")"
  fi
  rm -f "$PIDFILE"
  # Port sweep: anything still holding the port from an earlier run of this server.
  for p in $(lsof -ti tcp:$PORT -sTCP:LISTEN 2>/dev/null); do
    if ps -o command= -p "$p" | grep -q -E "http.server $PORT|serve_range.py $PORT"; then kill "$p" && echo "swept pid $p"; fi
  done
}

start() {
  if lsof -ti tcp:$PORT -sTCP:LISTEN >/dev/null 2>&1; then
    echo "port $PORT is busy:"; lsof -i tcp:$PORT -sTCP:LISTEN; exit 1
  fi
  cd "$DIR"
  nohup python3 -I "$DIR/serve_range.py" $PORT "$DIR" >>"$LOG" 2>&1 &
  echo $! > "$PIDFILE"
  sleep 1
  if kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    echo "serving $DIR on http://127.0.0.1:$PORT (pid $(cat "$PIDFILE"), log $LOG)"
  else
    echo "failed to start; see $LOG"; tail -5 "$LOG"; exit 1
  fi
}

case "${1:-}" in
  start) start ;;
  stop) stop ;;
  restart) stop; start ;;
  *) echo "usage: $0 start | stop | restart"; exit 2 ;;
esac
