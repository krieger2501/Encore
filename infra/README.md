# Running the crew server

The server runs behind the shared edge of its machine: one Caddy that owns ports 80 and 443 for all projects. Encore only brings
its containers, its Caddy snippet, and a script each for deployments and backups. The rules are in the contract of the edge
repository, and `bin/edge check encore -f infra/prod/compose.yaml` checks them.

| File | Content |
| --- | --- |
| `prod/compose.yaml` | Server and Postgres. No open port, only the edge reaches the server |
| `prod/edge.caddy` | Address and headers |
| `prod/bin/deploy.sh` | Rolls out one commit, goes back by itself if something fails |
| `prod/bin/backup.sh` | Called by the edge every night |
| `compose.yaml` | The same on your own Mac, for the simulator |
| `test.sh` | Plays all of this in CI: deployment, the app's client through Caddy, a broken version, backup and restore |

## Set up once

Encore is registered in the edge repository with index 5. `prod/compose.yaml` relies on that, it contains the address `10.203.5.2`.

1. **DNS:** `encore.krieger2501.de` points to the server.
2. **On your Mac:** make a key that only deploys, and show its public half.

   ```sh
   ssh-keygen -t ed25519 -N "" -C ci-encore -f ci-encore && cat ci-encore.pub
   ```

3. **On the server,** as administrator. Put the public half into the first line.

   ```sh
   KEY='ssh-ed25519 AAAA… ci-encore'

   (cd /opt/edge && git pull && bin/edge apply)
   sudo install -d -o deploy -g deploy -m 0750 /opt/encore /opt/encore/env
   # The scripts for the first deployment. Later ones bring their own.
   sudo -u deploy bash -c 'curl -fsSL https://github.com/krieger2501/Encore/archive/refs/heads/main.tar.gz |
     tar -xzf - -C /opt/encore --strip-components=3 Encore-main/infra/prod'
   # New passwords, but never a second time: the database keeps the first ones.
   sudo -u deploy bash -c 'cd /opt/encore/env && [ ! -e postgres.env ] || exit 0
     umask 077; password=$(openssl rand -hex 24)
     printf "POSTGRES_PASSWORD=%s\nENCORE_PASSWORD=%s\n" "$(openssl rand -hex 24)" "$password" > postgres.env
     printf "DATABASE_URL=postgres://encore:%s@postgres:5432/encore\n" "$password" > server.env'
   # This key may do nothing but deploy.
   echo "command=\"/opt/encore/bin/deploy.sh\",restrict $KEY" | sudo -u deploy tee -a ~deploy/.ssh/authorized_keys
   ```

4. **On your Mac again:** give GitHub the key and the address, then delete the key here.

   ```sh
   HOST=<address of the server>
   REPO=krieger2501/Encore
   gh api -X PUT repos/$REPO/environments/production
   gh variable set DEPLOY_HOST --env production --repo $REPO --body "$HOST"
   gh secret set DEPLOY_SSH_KEY --env production --repo $REPO < ci-encore
   ssh-keyscan -t ed25519 "$HOST" | gh secret set DEPLOY_KNOWN_HOSTS --env production --repo $REPO
   rm ci-encore ci-encore.pub
   ```

5. **First deployment:** see below. If the address has no certificate after a few minutes, look into the log of the edge:
   `docker logs edge-caddy 2>&1 | grep encore`. If it stops at pulling the image, the token of the server for ghcr.io does not see the new
   package `encore-server`. Make the package public, or give the token access, and run it again.
6. **App:** add `CREW_SERVER = encore.krieger2501.de` to `ios/Local.xcconfig`.

## Links that open the app

An invitation leads to `https://encore.krieger2501.de/join/…`, a page with a button that opens Encore. With the paid Apple Developer
Program, iOS skips the page:

1. Add `PAID_ACCOUNT = YES` to `ios/Local.xcconfig`, with the team of the paid account in `DEVELOPMENT_TEAM`, and install the app again.
2. Add `APP_ID=<team>.<bundle identifier>` to `/opt/encore/env/server.env` on the server and deploy.

Apple keeps a copy of the file behind this, so it can take a day until every iPhone knows it.

## Notices

The server tells people when somebody cheers, and on Sundays when they are close behind. Also only with the paid Apple Developer Program,
after the two steps above:

1. On developer.apple.com under Certificates, Identifiers & Profiles, Keys, add a key with Apple Push Notifications service, for
   sandbox and production. Download the `.p8` file, which works only once, and note the ID of the key. Keep the file somewhere safe.
2. On your Mac, turn the file into one line: `base64 -i AuthKey_XXXXXXXXXX.p8 | tr -d '\n'`
3. Add `APNS_KEY=<that line>` and `APNS_KEY_ID=<ID of the key>` to `/opt/encore/env/server.env` and deploy. The server does not start
   if one of them, or `APP_ID`, is missing or wrong. The deployment then goes back by itself.

Without these lines the server offers no notices and the app does not ask. Delete the lines and deploy to turn all of them off.

## Deploy

Actions, Deploy, Run workflow. It runs all checks, builds the image and rolls it out. With an older commit it goes back to that
version. The database does not go back, so a migration must always leave the version before it working.

## A new major version of Postgres

A new major version refuses to start as long as the data of the old one is in the volume. The deployment then goes back by itself.
Change the version in `prod/compose.yaml`, `compose.yaml` and `.github/workflows/server.yml` together, and move the data by hand:

```sh
cd /opt/encore
sudo -u deploy docker compose stop server
sudo -u deploy docker compose exec -T postgres pg_dump -U postgres -Fc encore | sudo tee /root/encore.dump >/dev/null
sudo ls -l /root/encore.dump                 # must not be empty
sudo -u deploy docker compose down -v        # deletes the old database
```

Then deploy, and put the dump back as described below, with `/root/encore.dump`.

## Start over with an empty database

Deletes all crews of everybody. Afterwards, deploy again.

```sh
cd /opt/encore && sudo -u deploy docker compose down -v
```

## Restore a backup

The dump contains everything a crew shares. Fetch it on the server:

```sh
sudo bash -c 'set -a; . /etc/edge/backup.env
  restic restore latest --tag encore --target /tmp/restore-encore'
R=/tmp/restore-encore/var/backups/edge/encore
```

On an empty machine, first do steps 1 to 4, but copy `$R/env` to `/opt/encore/env` instead of making new passwords, and deploy the
commit in `$R/.env`. Then replace the database:

```sh
cd /opt/encore
sudo -u deploy docker compose stop server
sudo -u deploy docker compose exec -T postgres psql -U postgres \
  -c 'DROP DATABASE encore WITH (FORCE)' -c 'CREATE DATABASE encore OWNER encore'
sudo cat "$R/encore.dump" | sudo -u deploy docker compose exec -T postgres pg_restore -U postgres -d encore --exit-on-error
sudo -u deploy docker compose up -d --wait
sudo rm -rf /tmp/restore-encore
```

CI does the last part with every change. Restoring from the real storage still has to be tried once by hand.
