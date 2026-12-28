#!/usr/bin/env bash
# The edge runs this every night as root and then encrypts and uploads what is in the folder.
# How to get everything back: infra/README.md.
set -euo pipefail

out="$(cd "${1:?usage: backup.sh <output-dir>}" && pwd -P)"
cd "$(dirname "${BASH_SOURCE[0]}")/.."

docker compose exec -T postgres pg_dump -U postgres -Fc encore >"$out/encore.dump"
cp -a compose.yaml edge.caddy .env env "$out/"

# An empty dump is a failed backup.
[ -s "$out/encore.dump" ]
