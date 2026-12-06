#!/usr/bin/env zsh
set -euo pipefail

# ============================================================================
# present.sh
# Launches a lightweight local server so two browser windows stay synced in
# real time via BroadcastChannel:
#   1. Audience Window  -> share ONLY this window on Zoom/Meet or Projector
#   2. Presenter Window -> keep private on your laptop screen (notes + timer!)
# ============================================================================

SLIDES_DIR="${0:A:h}"
PORT="${1:-8765}"
AUDIENCE_URL="http://127.0.0.1:${PORT}/dev_days_deck.html"
PRESENTER_URL="http://127.0.0.1:${PORT}/dev_days_deck.html#presenter"

echo "Starting local slide server on http://127.0.0.1:${PORT} ..."
echo "  1) Audience Window (SHARE THIS WINDOW):  ${AUDIENCE_URL}"
echo "  2) Private Presenter Console (DO NOT SHARE): ${PRESENTER_URL}"
echo "Press Ctrl+C when finished presenting."

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$SLIDES_DIR" >/dev/null 2>&1 &
SERVER_PID=$!
trap "kill $SERVER_PID 2>/dev/null || true" EXIT INT TERM

sleep 0.5
open "$AUDIENCE_URL"
open "$PRESENTER_URL"

wait "$SERVER_PID"
