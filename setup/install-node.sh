#!/usr/bin/env bash
# Installs Node.js 24 LTS into ~/.local/node (no sudo), checksum-verified.
set -euo pipefail
base=https://nodejs.org/dist/latest-v24.x
tmp=$(mktemp -d)
cd "$tmp"
sums=$(curl -fsSL "$base/SHASUMS256.txt")
f=$(grep -o 'node-v[0-9.]*-linux-x64.tar.xz' <<<"$sums" | head -1)
echo "Downloading $f ..."
curl -fsSLO "$base/$f"
grep " $f\$" <<<"$sums" | sha256sum -c -
mkdir -p "$HOME/.local/node"
tar -xJf "$f" -C "$HOME/.local/node" --strip-components=1
line='export PATH="$HOME/.local/node/bin:$HOME/.local/bin:$PATH"'
grep -qxF "$line" "$HOME/.bashrc" || echo "$line" >> "$HOME/.bashrc"
rm -rf "$tmp"
echo "Node $("$HOME/.local/node/bin/node" -v), npm $("$HOME/.local/node/bin/npm" -v) installed."
