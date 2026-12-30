#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
unit=deadsilly-explorer
case "${1:-}" in
  start)
    if ! systemctl --user is-active --quiet "$unit"; then
      systemd-run --user --collect --unit="$unit" --working-directory="$PWD" \
        --property=Restart=on-failure --property=RestartSec=4 --property=UMask=0077 \
        /usr/bin/python3 "$PWD/tools/explorer/serve.py"
    fi ;;
  stop) systemctl --user stop "$unit" ;;
  status) systemctl --user status "$unit" --no-pager ;;
  *) echo "Usage: $0 start|stop|status" >&2; exit 2 ;;
esac
