#!/usr/bin/env bash
set -e
sudo wg-quick down "$(basename "$(find /etc/wireguard -maxdepth 1 -name '*.conf' | head -n 1)" .conf)"
