#!/usr/bin/env bash
set -e
cd "$HOME/tower-desktop"

CONFIG=$(find . -maxdepth 1 -name '*.conf' -print -quit)

if [ -z "$CONFIG" ]; then
  echo "No WireGuard configuration found."
  echo "A valid VPN provider configuration is required."
  exit 1
fi

NAME=$(basename "$CONFIG" .conf)
sudo install -m 600 "$CONFIG" "/etc/wireguard/$NAME.conf"

echo "Connecting to VPN: $NAME"
sudo wg-quick up "$NAME"
sudo wg show
