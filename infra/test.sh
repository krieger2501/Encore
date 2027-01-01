#!/usr/bin/env bash
# Plays the server on a machine that can be thrown away: the real scripts, the real network, and a Caddy in place of the
# edge. Only for CI, it writes to /opt and /etc.
#   infra/test.sh <image that was just built>
set -euo pipefail

image="${1:?usage: test.sh <image>}"
[ "${CI:-}" = true ] || { echo "This changes /opt and /etc, so it only runs in CI." >&2; exit 2; }

infra="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
host="encore.krieger2501.de"
good="$(printf 'a%.0s' {1..40})"
broken="$(printf 'b%.0s' {1..40})"

step() { printf '\n== %s\n' "$1"; }
expect() { [ "$2" = "$3" ] || { echo "$1: expected $2, got $3" >&2; exit 1; }; }
status() { curl -s -o /dev/null -w '%{http_code}' "$@"; }
query() { docker compose -f /opt/encore/compose.yaml exec -T postgres psql -U postgres -d encore -Atc "$1"; }

step "A machine like the real one"
sudo install -d -o "$USER" /opt/encore /opt/encore/env /opt/edge /opt/edge/bin /opt/edge/sites /opt/shim
docker network create --subnet 10.203.5.0/24 --ip-range 10.203.5.128/25 proxy-encore
cat >/opt/edge/Caddyfile <<'CADDY'
{
	local_certs
}
(edge-headers) {
	header X-Content-Type-Options nosniff
}
(edge-compress) {
	encode zstd gzip
}
(edge-deny) {
	@edge_deny path {args[:]}
	respond @edge_deny 404
}
localhost {
	respond ok
}
import /etc/caddy/sites/*.caddy
CADDY
cat >/opt/edge/bin/edge <<'EDGE'
#!/usr/bin/env bash
set -euo pipefail
[ "$1" = install-snippet ] || exit 0
cp "$3" "/opt/edge/sites/$2.caddy"
docker exec edge-caddy caddy reload --config /etc/caddy/Caddyfile
EDGE
# The image is only on this machine, there is nothing to pull.
cat >/opt/shim/docker <<SHIM
#!/usr/bin/env bash
if [ "\$1 \${2:-}" = "compose pull" ]; then exit 0; fi
exec $(command -v docker) "\$@"
SHIM
chmod +x /opt/edge/bin/edge /opt/shim/docker
docker run -d --name edge-caddy --network proxy-encore --ip 10.203.5.2 \
  -v /opt/edge/Caddyfile:/etc/caddy/Caddyfile:ro -v /opt/edge/sites:/etc/caddy/sites:ro caddy:2
root=/data/caddy/pki/authorities/local/root.crt
timeout 30 bash -c "until docker exec edge-caddy test -s $root; do sleep 1; done"
docker exec edge-caddy cat $root | sudo tee /usr/local/share/ca-certificates/edge.crt >/dev/null
sudo update-ca-certificates >/dev/null
# Straight to the container: on some runners something else already has port 443.
echo "10.203.5.2 $host" | sudo tee -a /etc/hosts >/dev/null

step "First deployment"
password="$(openssl rand -hex 24)"
sed "s/CHANGE_ME/$password/" "$infra/prod/env/server.env.example" >/opt/encore/env/server.env
sed "s/CHANGE_ME/$password/" "$infra/prod/env/postgres.env.example" >/opt/encore/env/postgres.env
chmod 600 /opt/encore/env/*.env
docker tag "$image" "ghcr.io/krieger2501/encore-server:$good"
deploy() { tar -czf - -C "$infra/prod" . | PATH="/opt/shim:$PATH" "$infra/prod/bin/deploy.sh" "$1"; }
deploy "$good"

step "What the internet sees"
expect "/healthz" 200 "$(status "https://$host/healthz")"
expect "/readyz" 404 "$(status "https://$host/readyz")"
expect "an invitation" 200 "$(status "https://$host/join/HANTEL-482719")"
expect "what the page may load" 1 "$(curl -s -D - -o /dev/null "https://$host/join/HANTEL-482719" | grep -ic "^content-security-policy:.*sha256-")"
expect "what everything else may load" 1 "$(curl -s -D - -o /dev/null "https://$host/healthz" | grep -ic "^content-security-policy: default-src 'none'; frame")"
expect "without an account" 401 "$(status "https://$host/v1/crews")"
expect "the server is no superuser" f "$(query "select rolsuper from pg_roles where rolname = 'encore'")"

step "The app and the server understand each other"
docker run --rm --network host -v "$infra/../packages:/encore:ro" -e "CREW_TEST_SERVER=https://$host" \
  -v /etc/ssl/certs/ca-certificates.crt:/etc/ssl/certs/ca-certificates.crt:ro swift:6.4 \
  bash -c "cp -r /encore /tmp/packages && cd /tmp/packages/CrewKit && swift test --filter LiveServerTests"

step "Nobody gets around the limits with a made-up address"
for try in {1..12}; do last="$(status -X POST -H "X-Forwarded-For: 1.1.1.$try" "https://$host/v1/people")"; done
expect "too many accounts from one address" 429 "$last"
other="$(docker run --rm --network proxy-encore curlimages/curl -sk -o /dev/null -w '%{http_code}' \
  --resolve "$host:443:10.203.5.2" -X POST "https://$host/v1/people")"
expect "an account from another address" 201 "$other"

step "A broken version goes back to the running one"
if deploy "$broken"; then echo "A version without an image was accepted." >&2; exit 1; fi
expect "the version" "IMAGE_TAG=$good" "$(cat /opt/encore/.env)"
expect "/healthz afterwards" 200 "$(status "https://$host/healthz")"

step "Backup and restore, as in the README"
people="$(query "select count(*) from person")"
[ "$people" -gt 0 ]
backup="$(mktemp -d)"
/opt/encore/bin/backup.sh "$backup"
ls -A "$backup"
cd /opt/encore
docker compose stop server
docker compose exec -T postgres psql -U postgres -c 'DROP DATABASE encore WITH (FORCE)' -c 'CREATE DATABASE encore OWNER encore'
docker compose exec -T postgres pg_restore -U postgres -d encore --exit-on-error <"$backup/encore.dump"
docker compose up -d --wait
expect "people after the restore" "$people" "$(query "select count(*) from person")"
expect "an account after the restore" 201 "$(docker run --rm --network proxy-encore curlimages/curl -sk -o /dev/null \
  -w '%{http_code}' --resolve "$host:443:10.203.5.2" -X POST "https://$host/v1/people")"

step "Everything works"
