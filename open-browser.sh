#!/usr/bin/env bash
cd "$HOME/tower-desktop"
export DISPLAY=:1
export PULSE_SINK=TowerAudio

# Bring an existing Chromium window to the front.
if wmctrl -lx 2>/dev/null | grep -qi chromium; then
    wmctrl -xa chromium || true
    exit 0
fi

# Start Chromium if it is not running.
if ! pgrep -f '[c]hrome.*tower-chromium-clean' >/dev/null; then
    pkill -f '[n]ode browser.js' 2>/dev/null || true
    sleep 1
    mkdir -p logs
    nohup node browser.js > logs/browser.log 2>&1 < /dev/null &
fi
