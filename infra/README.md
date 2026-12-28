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

1. **Edge repository:** `bin/edge project add encore 7/4/3`. It has to get index 5, because `prod/compose.yaml` contains the address
   `10.203.5.2`. Commit and push.
2. **DNS:** `encore.krieger2501.de` points to the server.
3. **On the server**, as administrator:

   ```sh
   cd /opt/edge && git pull && bin/edge apply
   sudo install -d -o deploy -g deploy -m 0750 /opt/encore /opt/encore/env
   sudo -u deploy bash -c '
     umask 077; cd /opt/encore/env; password=$(openssl rand -hex 24)
     printf "POSTGRES_PASSWORD=%s\nENCORE_PASSWORD=%s\n" "$(openssl rand -hex 24)" "$password" > postgres.env
     printf "DATABASE_URL=postgres://encore:%s@postgres:5432/encore\n" "$password" > server.env'
   ```

4. **Key for GitHub Actions:** `ssh-keygen -t ed25519 -N "" -C ci-encore -f ci-encore`. The public half goes into
   `~deploy/.ssh/authorized_keys`, and may do nothing but deploy:

   ```
   command="/opt/encore/bin/deploy.sh",restrict ssh-ed25519 AAAA… ci-encore
   ```

5. **GitHub**, Settings, Environments: create `production`, allow only the branch `main`, and add the variable `DEPLOY_HOST`
   (address of the server) and the secrets `DEPLOY_SSH_KEY` (private half) and `DEPLOY_KNOWN_HOSTS` (from `ssh-keyscan`).
6. **The scripts have to be there before the first deployment:**

   ```sh
   tar -czf - -C infra/prod . | ssh you@server 'sudo -u deploy tar -xzf - -C /opt/encore'
   ```

7. **First deployment:** see below. If the server may not pull the image, its token for ghcr.io needs access to the new package
   `encore-server`, or the package has to be made public. Then run the workflow again.
8. **App:** add `CREW_SERVER = encore.krieger2501.de` to `ios/Local.xcconfig`.

## Deploy

Actions, Deploy, Run workflow. It runs all checks, builds the image and rolls it out. With an older commit it goes back to that
version. The database does not go back, so a migration must always leave the version before it working.

## Restore a backup

The dump contains everything a crew shares. Fetch it on the server:

```sh
sudo bash -c 'set -a; . /etc/edge/backup.env
  restic restore latest --tag encore --target /tmp/restore-encore'
R=/tmp/restore-encore/var/backups/edge/encore
```

On an empty machine, first do steps 1 to 3, but copy `$R/env` to `/opt/encore/env` instead of making new passwords, and deploy the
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
