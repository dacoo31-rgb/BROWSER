#!/usr/bin/env bash
set -Eeuo pipefail

cd "$HOME/tower-desktop"
export DISPLAY=:1
export PULSE_SINK=TowerAudio
mkdir -p logs

find_chromium_window() {
  command -v wmctrl >/dev/null 2>&1 || return 1
  wmctrl -lx 2>/dev/null | awk 'tolower($3) ~ /(chromium|chrome)/ { print $1; exit }'
}

focus_chromium() {
  local window_id
  window_id="$(find_chromium_window || true)"
  [[ -n "$window_id" ]] || return 1
  wmctrl -ia "$window_id" >/dev/null 2>&1
}

# If Chromium is already visible, activate its actual window.
if focus_chromium; then
  exit 0
fi

# Give an already-starting browser a moment to create its window.
if pgrep -f '[n]ode browser.js' >/dev/null 2>&1; then
  for _ in {1..8}; do
    sleep 1
    if focus_chromium; then
      exit 0
    fi
  done

  # The controller is alive but has no usable window. Restart only TOWER's
  # browser profile/process, not the desktop or audio services.
  pkill -f '[n]ode browser.js' 2>/dev/null || true
  sleep 2
  pkill -f '[t]ower-chromium-clean' 2>/dev/null || true
  sleep 1
fi

# Start the browser controller and wait until its Chromium window exists.
nohup env DISPLAY=:1 PULSE_SINK=TowerAudio node browser.js \
  >> logs/browser.log 2>&1 < /dev/null &

for _ in {1..20}; do
  sleep 1
  if focus_chromium; then
    exit 0
  fi
  if ! pgrep -f '[n]ode browser.js' >/dev/null 2>&1; then
    break
  fi
done

echo "TOWER Chromium did not create a visible window. Recent browser log:" >&2
tail -40 logs/browser.log >&2 || true
exit 1
