#!/usr/bin/env bash
set -e

cd "$HOME/tower-desktop"

MODE="${1:-}"

if [[ "$MODE" != "on" && "$MODE" != "off" ]]; then
  echo "Usage: ./tor-toggle.sh on"
  echo "   or: ./tor-toggle.sh off"
  exit 1
fi

if [[ "$MODE" == "on" ]]; then
  if ! ss -lnt | grep -q '127.0.0.1:9050'; then
    sudo service tor start
  fi
fi

python3 - "$MODE" <<'PY'
from pathlib import Path
import sys

mode = sys.argv[1]
p = Path("browser.js")
s = p.read_text()
proxy = '        "--proxy-server=socks5://127.0.0.1:9050",'

if mode == "on":
    if proxy not in s:
        marker = '        "--load-extension=/home/codespace/tower-extensions",'
        if marker not in s:
            raise SystemExit("Could not find browser extension setting. No changes made.")
        s = s.replace(marker, marker + "\n" + proxy, 1)
else:
    s = s.replace(proxy + "\n", "")
    s = s.replace(proxy, "")

p.write_text(s)
print("Tor " + mode.upper() + " configured.")
PY

pkill -f '[n]ode browser.js' || true
sleep 2

nohup env DISPLAY=:1 PULSE_SINK=TowerAudio node browser.js \
  > logs/browser.log 2>&1 < /dev/null &

sleep 3
echo "TOWER browser restarted. Tor is $MODE."
