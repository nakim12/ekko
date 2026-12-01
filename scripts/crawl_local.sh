#!/usr/bin/env bash
# Run the Phase 1 supervisor on this Mac instead of Fly.io (crawler/README.md, "Run locally").
#
#   scripts/crawl_local.sh start    # detached; survives closing the terminal
#   scripts/crawl_local.sh status   # running or not, last log lines, crawl progress
#   scripts/crawl_local.sh stop
#
# caffeinate keeps the Mac from idle-sleeping while it runs (closing the lid still sleeps it; the
# crawl then pauses and resumes). A crash or long network outage restarts the supervisor after a
# minute; every job resumes from disk. A rejected key (supervisor exit 0) stops the loop.
set -euo pipefail
cd "$(dirname "$0")/.."
DIR=data/raw/phase1
LOG=$DIR/crawl.log
PID=$DIR/crawl.pid
mkdir -p "$DIR"

running() { [[ -f $PID ]] && kill -0 "$(cat "$PID")" 2>/dev/null; }

loop() {
  source .venv/bin/activate
  while true; do
    echo "[$(date -u +%H:%M:%S)] local: starting supervisor"
    if python -m crawler.supervisor; then
      echo "[$(date -u +%H:%M:%S)] local: supervisor stopped cleanly (key rejected?); not restarting"
      break
    fi
    echo "[$(date -u +%H:%M:%S)] local: supervisor crashed; restarting in 60 s"
    sleep 60
  done
}

case "${1:-}" in
  start)
    if running; then echo "already running (pid $(cat "$PID"))"; exit 0; fi
    nohup caffeinate -is "$0" _loop >> "$LOG" 2>&1 &
    echo $! > "$PID"
    echo "started (pid $!); log: $LOG"
    ;;
  _loop) loop ;;
  stop)
    if running; then
      pkill -TERM -P "$(cat "$PID")" 2>/dev/null || true   # the loop under caffeinate
      kill "$(cat "$PID")" 2>/dev/null || true
      pkill -f "crawler.supervisor" 2>/dev/null || true
      rm -f "$PID"; echo "stopped"
    else
      echo "not running"
    fi
    ;;
  status)
    if running; then echo "running (pid $(cat "$PID"))"; else echo "not running"; fi
    echo "--- last log lines"; tail -n 8 "$LOG" 2>/dev/null || true
    echo "--- progress"
    source .venv/bin/activate && python -m crawler.phase1 status
    ;;
  *) echo "usage: $0 start|status|stop"; exit 1 ;;
esac
