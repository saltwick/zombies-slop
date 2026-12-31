#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
unit=dead-silly-relay.service
config="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
case "${1:-}" in
  start)
    [[ -d node_modules/ws ]] || npm ci --ignore-scripts --no-fund --no-audit
    mkdir -p "$config"
    if [[ -e "$config/$unit" ]] && ! grep -q '^# Managed by Dead Silly relay$' "$config/$unit"; then
      echo "Existing unrelated unit. Stopping." >&2; exit 1
    fi
    mode=${RELAY_PROXY:-tailscale}
    case "$mode" in none|tailscale|cloudflare) ;; *) echo 'Unknown proxy mode' >&2; exit 2;; esac
    cat >"$config/$unit" <<EOF
# Managed by Dead Silly relay
[Unit]
Description=Dead Silly playtest relay
After=network.target
[Service]
Environment=RELAY_PROXY=$mode
ExecStartPre=/usr/bin/python3 -I "$PWD/serve.py" --probe
ExecStart=/usr/bin/python3 -I "$PWD/serve.py"
StateDirectory=dead-silly-relay
StateDirectoryMode=0700
UMask=0077
NoNewPrivileges=true
LimitCORE=0
LimitNOFILE=160
MemoryMax=384M
MemorySwapMax=0
TasksMax=40
CPUQuota=80%
LogRateLimitIntervalSec=30
LogRateLimitBurst=10
Restart=always
RestartSec=2
TimeoutStopSec=5
[Install]
WantedBy=default.target
EOF
    systemctl --user daemon-reload
    systemctl --user enable "$unit"
    systemctl --user restart "$unit"
    ;;
  stop) systemctl --user disable --now "$unit" ;;
  status) systemctl --user status --no-pager "$unit" ;;
  logs) journalctl --user -u "$unit" --no-pager -n 60 ;;
  probe) STATE_DIRECTORY=/nonexistent exec /usr/bin/python3 -I serve.py --probe ;;
  *) echo "Usage: relay/serve.sh start|stop|status|logs|probe" >&2; exit 2 ;;
esac
