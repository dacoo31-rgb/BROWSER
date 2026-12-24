#!/usr/bin/env bash
set -e
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 6080/tcp
sudo ufw allow 6081/tcp
echo "Firewall rules prepared."
echo "Firewall remains disabled until Codespaces connectivity is tested."
sudo ufw status verbose
