#!/usr/bin/env bash
set -Eeuo pipefail

cd "$HOME/tower-desktop"
mkdir -p logs

MODE="${1:-}"
STATE_FILE="$HOME/tower-desktop/.tor-enabled"
PROFILE="$HOME/tower-chromium-clean"

if [[ "$MODE" != "on" && "$MODE" != "off" ]]; then
  echo "Usage: ./tor-toggle.sh on|off" >&2
  exit 2
fi

if [[ "$MODE" == "on" ]]; then
  if ! ss -lnt 2>/dev/null | grep -q '127.0.0.1:9050'; then
    if ! sudo -n service tor start; then
      echo "Could not start Tor without an interactive sudo prompt. Run: sudo service tor start" >&2
      exit 1
    fi
  fi
  for _ in {1..15}; do
    ss -lnt 2>/dev/null | grep -q '127.0.0.1:9050' && break
    sleep 1
  done
  if ! ss -lnt 2>/dev/null | grep -q '127.0.0.1:9050'; then
    echo "Tor did not start listening on 127.0.0.1:9050." >&2
    exit 1
  fi
  touch "$STATE_FILE"
else
  rm -f "$STATE_FILE"
fi

# Stop the controller and only Chromium using TOWER's dedicated profile.
pkill -f '[n]ode browser.js' 2>/dev/null || true
sleep 2
pkill -f "[t]ower-chromium-clean" 2>/dev/null || true
sleep 2

if pgrep -af "[t]ower-chromium-clean" >/dev/null; then
  echo "A Chromium process is still using the TOWER profile; not starting a second copy." >&2
  pgrep -af "[t]ower-chromium-clean" >&2
  exit 1
fi

nohup env DISPLAY=:1 PULSE_SINK=TowerAudio node browser.js \
  >> logs/browser.log 2>&1 < /dev/null &

echo "TOWER browser restart requested. Tor is $MODE."
