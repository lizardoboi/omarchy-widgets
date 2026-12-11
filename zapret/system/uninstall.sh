#!/usr/bin/env bash
# Remove the zapret bar widget's system integration.
# Run as root: sudo ~/.config/omarchy/plugins/lizardoboi.zapret/system/uninstall.sh
set -euo pipefail

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  echo "Run this script as root (sudo)." >&2
  exit 1
fi

SERVICE="zapret_discord_youtube"

systemctl disable --now "$SERVICE" 2>/dev/null || true
rm -f "/etc/systemd/system/$SERVICE.service"
rm -f "/etc/sudoers.d/zapret-widget"
systemctl daemon-reload
echo "Removed the systemd unit and sudoers rule."
echo "User data stays in ~/.local/share/zapret-linux and ~/.cache/zapret-widget."
