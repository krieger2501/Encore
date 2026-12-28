#!/usr/bin/env bash
# Rolls out one commit. This is all that the key of GitHub Actions may run on the server:
#   command="/opt/encore/bin/deploy.sh",restrict ssh-ed25519 AAAA… ci-encore
# The new version of this folder comes in on stdin, this script included, so it counts from the next time on:
#   tar -czf - -C infra/prod . | ssh deploy@server <git-sha>
set -euo pipefail

NAME="encore"
DIR="/opt/$NAME"
EDGE="/opt/edge/bin/edge"
HEALTH_URL="https://encore.krieger2501.de/healthz"

rollback() {
  echo "deploy failed, rolling back" >&2
  trap - ERR
  if [ -e .prev/compose.yaml ]; then
    cp -a .prev/. .
    docker compose up -d --remove-orphans || true
    if [ -f edge.caddy ]; then "$EDGE" install-snippet "$NAME" edge.caddy || true; fi
  fi
  exit 1
}

main() {
  local sha="${SSH_ORIGINAL_COMMAND:-${1:-}}" f
  [[ $sha =~ ^[0-9a-f]{40}$ ]] || { echo "usage: deploy.sh <git-sha> < config.tar.gz" >&2; exit 2; }

  cd "$DIR"
  exec 8>"$DIR/.deploy.lock"
  flock -n 8 || { echo "another deploy of $NAME is running" >&2; exit 1; }

  # 1. Keep the running version, a failure goes back to it.
  rm -rf .prev && mkdir .prev
  for f in compose.yaml edge.caddy .env bin; do
    if [ -e "$f" ]; then cp -a "$f" .prev/; fi
  done
  trap rollback ERR

  # 2. Unpack the new one. Secrets in env/ never come from outside.
  tar -xzf - --no-same-owner --exclude=./env --exclude=env
  printf 'IMAGE_TAG=%s\n' "$sha" >.env

  # 3. The database first: if that fails, the running server has not noticed anything.
  "$EDGE" check "$NAME" -f compose.yaml
  docker compose pull --quiet
  docker compose run --rm -T server node dist/migrate.mjs </dev/null
  docker compose up -d --remove-orphans --wait
  "$EDGE" install-snippet "$NAME" edge.caddy
  # The very first time, the edge still has to get a certificate.
  curl -fsS --retry 24 --retry-delay 5 --retry-all-errors -o /dev/null "$HEALTH_URL"

  trap - ERR
  echo "deployed $NAME $sha"
}

# Everything runs inside of main, so bash has read the whole file before the new one replaces it.
main "$@"
