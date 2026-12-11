#!/usr/bin/env bash
# One-time system setup for the lizardoboi.zapret bar widget.
# Run as root:  sudo ~/.config/omarchy/plugins/lizardoboi.zapret/system/install.sh
set -euo pipefail

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  echo "Run this script as root (sudo)." >&2
  exit 1
fi

USER_NAME="${SUDO_USER:-}"
if [ -z "$USER_NAME" ] || [ "$USER_NAME" = "root" ]; then
  echo "Run this installer through sudo from your desktop user account." >&2
  exit 1
fi
USER_HOME="$(getent passwd "$USER_NAME" | cut -d: -f6)"
DIR="$USER_HOME/.local/share/zapret-linux"
SERVICE="zapret_discord_youtube"
UNIT="/etc/systemd/system/$SERVICE.service"
SUDOERS="/etc/sudoers.d/zapret-widget"

if [ ! -x "$DIR/service.sh" ]; then
  echo "Adapter not found at $DIR (run the user-level setup first)." >&2
  exit 1
fi
if [ ! -x "$USER_HOME/.local/bin/zapret-ctl" ]; then
  echo "zapret-ctl not found at $USER_HOME/.local/bin (run the user-level setup first)." >&2
  exit 1
fi

echo "== sudoers: allow $USER_NAME to start/stop the zapret service"
cat >"$SUDOERS" <<EOF
# zapret bar widget: manage only the zapret DPI-bypass unit
$USER_NAME ALL=(root) NOPASSWD: /usr/bin/systemctl start $SERVICE, /usr/bin/systemctl stop $SERVICE, /usr/bin/systemctl restart $SERVICE
EOF
chmod 0440 "$SUDOERS"
visudo -cf "$SUDOERS" >/dev/null

echo "== systemd unit: $UNIT"
cat >"$UNIT" <<EOF
[Unit]
Description=Zapret DPI bypass (Flowseal strategies)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=$DIR
ExecStart=/usr/bin/env bash $DIR/service.sh daemon
ExecStop=-/usr/bin/env bash $DIR/service.sh kill
Restart=on-failure
RestartSec=5
TimeoutStopSec=20

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable "$SERVICE" >/dev/null

echo
echo "Installation complete."
echo "Service is installed but stopped. Use the bar icon to turn it on."
echo "The strategy update timer runs as $USER_NAME (already enabled)."
