#!/usr/bin/env bash
set +x
set -euo pipefail
umask 077
if [[ $# != 1 || ! -s "$1" ]]; then echo 'Usage: relay/deploy.sh /path/to/private-token-file' >&2; exit 2; fi
token_file="$(realpath "$1")"
cd "$(dirname "$0")"
export WRANGLER_SEND_METRICS=false
npm ci --ignore-scripts --no-fund --no-audit
./check.sh
dir="${XDG_CONFIG_HOME:-$HOME/.config}/dead-silly"
mkdir -p "$dir"
if [[ ! -s "$dir/relay-reset" ]]; then
  node -e 'process.stdout.write(require("node:crypto").randomBytes(32).toString("hex"))' > "$dir/relay-reset"
fi
unset WRANGLER_LOG WRANGLER_LOG_SANITIZE
CLOUDFLARE_API_TOKEN="$(<"$token_file")"
export CLOUDFLARE_API_TOKEN
./node_modules/.bin/wrangler deploy
./node_modules/.bin/wrangler secret put RESET_TOKEN < "$dir/relay-reset"
