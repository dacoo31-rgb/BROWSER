#!/usr/bin/env bash
set -e

cd "$HOME/tower-desktop"
export DISPLAY=:1

mkdir -p logs

echo "Starting Tower Defense desktop..."

if ! pgrep -x Xvfb >/dev/null; then
  Xvfb :1 -screen 0 1280x720x24 > logs/xvfb.log 2>&1 &
  sleep 2
fi

if ! pgrep -f "startxfce4" >/dev/null; then
  dbus-launch --exit-with-session startxfce4 > logs/xfce.log 2>&1 &
  sleep 3
fi

pulseaudio --start --exit-idle-time=-1 --log-target=file:logs/pulse.log || true
sleep 2

if ! pactl list short sinks | grep -q "TowerAudio"; then
  pactl load-module module-null-sink \
    sink_name=TowerAudio \
    sink_properties=device.description=TowerAudio
fi

pactl set-default-sink TowerAudio

if ! pgrep -x x11vnc >/dev/null; then
  nohup x11vnc -display :1 -localhost -forever -shared -nopw \
    -rfbport 5901 > logs/vnc.log 2>&1 < /dev/null &
fi

if ! pgrep -f "websockify.*6080" >/dev/null; then
  websockify --web=/usr/share/novnc \
    6080 127.0.0.1:5901 > logs/websockify.log 2>&1 &
fi

if ! pgrep -f "node audio-server.js" >/dev/null; then
  nohup node audio-server.js > logs/audio.log 2>&1 &
fi

sleep 2

if ! pgrep -f "node browser.js" >/dev/null; then
  nohup env PULSE_SINK=TowerAudio \
    node browser.js > logs/browser.log 2>&1 &
fi

echo "Tower Defense startup commands completed."
