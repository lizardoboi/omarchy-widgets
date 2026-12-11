#!/usr/bin/env bash
# User-level setup for the lizardoboi.zapret bar widget.
# Installs the Flowseal adapter, the control helper and the update timer.
# Run as your desktop user (not root), then run system/install.sh with sudo.
set -euo pipefail

HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
PLUGIN="$(dirname "$HERE")"
DIR="$HOME/.local/share/zapret-linux"
REPO="${ZAPRET_REPO:-https://github.com/Sergeydigl3/zapret-discord-youtube-linux.git}"
STRATEGY="${ZAPRET_STRATEGY:-general_alt.bat}"

echo "== Flowseal adapter: $DIR"
if [ ! -d "$DIR/.git" ]; then
  mkdir -p "$(dirname "$DIR")"
  git clone --depth 1 "$REPO" "$DIR"
fi

if [ ! -f "$DIR/conf.env" ]; then
  echo "== writing $DIR/conf.env (strategy: $STRATEGY)"
  cat >"$DIR/conf.env" <<EOF
interface=any
gamefiltertcp=false
gamefilterudp=false
strategy=$STRATEGY
firewall_backend=auto
EOF
else
  echo "== keeping existing $DIR/conf.env"
fi

echo "== downloading pinned Flowseal strategies / nfqws"
(cd "$DIR" && ./service.sh download-deps -d)

echo "== installing zapret-ctl"
install -Dm755 "$PLUGIN/system/zapret-ctl" "$HOME/.local/bin/zapret-ctl"

echo "== installing update timer (daily, 04:00)"
install -Dm644 "$PLUGIN/system/zapret-update.service" "$HOME/.config/systemd/user/zapret-update.service"
install -Dm644 "$PLUGIN/system/zapret-update.timer" "$HOME/.config/systemd/user/zapret-update.timer"
systemctl --user daemon-reload
systemctl --user enable --now zapret-update.timer

echo
echo "User-level setup complete."
echo "Next: sudo $PLUGIN/system/install.sh"
echo "Then add the widget: omarchy bar put lizardoboi.zapret --section right"
