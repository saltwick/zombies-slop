#!/usr/bin/env bash
# Run once on the owner's Linux machine. Only the public half belongs in the game.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
dir="$HOME/.config/deadsilly"
user="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Dead Silly"
mkdir -p "$dir" "$user"
key="$dir/owner.key"
for file in "$key" "$user/owner.key" data/owner.pub; do
    if [[ -e "$file" || -L "$file" ]]; then
        echo "Already exists: $file" >&2
        exit 1
    fi
done
tmp=$(mktemp -d "$dir/.make.XXXXXX")
trap 'rm -f "$tmp/key" "$tmp/public"; rmdir "$tmp"' EXIT
openssl genrsa -traditional -out "$tmp/key" 3072 2>/dev/null
openssl rsa -in "$tmp/key" -pubout -out "$tmp/public" 2>/dev/null
chmod 600 "$tmp/key"
ln "$tmp/key" "$key"
ln -s "$key" "$user/owner.key"
( set -C; cat "$tmp/public" > data/owner.pub )
chmod 644 data/owner.pub
