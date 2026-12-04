# create-svelte

Everything you need to build a Svelte project, powered by [`create-svelte`](https://github.com/sveltejs/kit/tree/master/packages/create-svelte).

## Creating a project

If you're seeing this, you've probably already done this step. Congrats!

```bash
# create a new project in the current directory
npm create svelte@latest

# create a new project in my-app
npm create svelte@latest my-app
```

## Developing

Once you've created a project and installed dependencies with `npm install` (or `pnpm install` or `yarn`), start a development server:

```bash
npm run dev

# or start the server and open the app in a new browser tab
npm run dev -- --open
```

## Local development with Docker

`./run.sh` opens a menu for the Docker development stack: the SvelteKit dev server, Postgres, and Valkey (a Redis-compatible cache). It needs [Docker](https://docs.docker.com/get-docker/) and [gum](https://github.com/charmbracelet/gum).

1. Copy `.env.example` to `.env` and fill in the Discord variables. The database and Redis URLs are ignored inside Docker; the stack points the app at its own containers. Commands run on the host, such as `pnpm db:migrate`, still use the values in `.env`, so run database commands through the menu.
2. Add `http://localhost:5173/api/oauth/discord/callback` as a redirect URI in the Discord application, and use it as `PRIVATE_DISCORD_REDIRECT_URI`, so signing in works locally.
3. Optionally copy `docker/.env.example` to `docker/.env` to change the database name or the host ports (app `5173`, Postgres `5433`, Valkey `6380`).
4. Run `./run.sh`.

From the menu you can run the app (it installs dependencies and runs migrations on start), run or generate migrations, open a psql shell, run any pnpm command in the container, reset the local database, export it to `docker/out/`, restore it from a dump there, and rebuild the images. Containers keep running after you leave the menu. Stop them with `docker compose -f docker/docker-compose.dev.yml down`.

## CI

GitHub Actions (`.github/workflows/ci.yml`) runs on pull requests and pushes to `master`:

- `pnpm install --frozen-lockfile`
- `pnpm lint`
- `pnpm check`
- `pnpm build`
- `drizzle-kit check` and a `drizzle-kit generate` dry run that fails if the schema has changes without a migration

## Deployment

Pushes to `master` that pass CI build a SHA-tagged image, push it to GHCR, and deploy it to the VPS over Tailscale and SSH (`.github/workflows/deploy.yml`). The job writes the server's `.env` from Doppler (project `url-shortener`, config `prd`) and runs `deploy.sh` in the app directory. To deploy the current `master` without pushing, run the workflow manually from the Actions tab or with `gh workflow run deploy.yml --ref master`; manual runs skip CI, and runs from any other branch are skipped.

Deploys are blue/green with zero downtime (`deploy.sh` on the server):

1. The idle color (`app-blue` / `app-green`) is pulled and migrations run as a discrete step. Migrations must stay backward-compatible with the release currently serving traffic.
2. The new container must pass its Docker healthcheck and a smoke test against `/api/health`. If it never becomes healthy, the deploy aborts and traffic never leaves the old version.
3. The stack's Caddy upstream (`caddy/upstream.caddy`) is rewritten and gracefully reloaded, with no dropped connections.
4. The previous color keeps running warm. Both colors share Valkey, and link deletions are broadcast so the warm color doesn't keep serving a deleted link from memory.

The stack's Caddy listens only on `127.0.0.1:4001`. The host's Caddy keeps terminating TLS for `url.pancho.moe` and proxying to that port.

To roll back, run `bash rollback.sh` in the app directory on the server: it flips Caddy back to the warm previous color. Database migrations are not reverted. To go back further than one release, redeploy an older image SHA.

Never run a blanket `docker compose up -d` on the server: it would recreate the warm color and destroy the rollback target. Always deploy through `deploy.sh`.

### Setup

GitHub (on the `production` environment or the repository):

- Secrets: `GHCR_USER`, `GHCR_TOKEN` (a token that can push and pull packages), `VPS_HOST` (the VPS's Tailscale hostname or IP), `VPS_SSH_PRIVATE_KEY`, `VPS_KNOWN_HOSTS` (the output of `ssh-keyscan <VPS_HOST>`).
- Variables: `TS_OAUTH_CLIENT_ID`, `TS_AUDIENCE`, `VPS_USER`, `VPS_APP_DIR`.

Tailscale: a workload identity federation credential for GitHub Actions (its client ID and audience go in `TS_OAUTH_CLIENT_ID` and `TS_AUDIENCE`) that can create `tag:ci` nodes, and an ACL rule that lets `tag:ci` reach the VPS on port 22.

Doppler: the `prd` config holds `ORIGIN=https://url.pancho.moe`, the Discord variables, and `PRIVATE_DATABASE_URL=postgres://<user>:<password>@host.docker.internal:5432/url-shortener`. `PRIVATE_REDIS_URL` is set by `docker-compose.deploy.yml` to the stack's Valkey, so its Doppler value is ignored. The Doppler CLI must be installed and logged in on the VPS for the deploying user.

Host Postgres: the app containers reach the host's Postgres through `host.docker.internal`, which resolves to the Docker bridge gateway (`172.17.0.1`). Connections arrive from the Docker subnets, not from localhost, so on the VPS:

1. In `postgresql.conf`, add the bridge gateway to `listen_addresses`, e.g. `listen_addresses = 'localhost,172.17.0.1'`.
2. In `pg_hba.conf`, allow the Docker subnets: `host url-shortener <user> 172.16.0.0/12 scram-sha-256`. Postgres sees the container's address on the stack's own network (e.g. `172.23.0.3`). If Docker has run out of `172.x` subnets and given the stack a `192.168.x.x` one (`docker network inspect <app dir>_default`), allow that subnet too.
3. If ufw drops incoming traffic by default: `sudo ufw allow from 172.16.0.0/12 to any port 5432 proto tcp`.
4. `sudo systemctl restart postgresql` (a new listen address needs a restart, not a reload).

Once this works, Postgres no longer needs to be reachable from the internet; you can reach it from your machine over Tailscale instead.

First deploy: `deploy.sh` removes the container started by `docker-run.sh` (named `url-shortener`) right before the stack's Caddy takes over `127.0.0.1:4001`, so expect a few seconds of downtime once. Any Redis container from that setup is left alone; remove it once the new stack is live. Production's migration history was recorded by drizzle-kit 0.x; the first `drizzle-kit migrate` from drizzle 1.0 upgrades that table in place without re-running migrations. To check beforehand, run `select id, hash, created_at from "./src/lib/server/db/schema.ts".migrations` read-only against production and confirm it lists three rows.

## Admin

Every user has a role, stored in `users.role`, and permissions are granted per role in `src/lib/server/permissions.ts`:

- `user` (the default for new sign-ins): create short URLs.
- `trusted`: also choose a custom slug. Users who had `is_allowed_custom_slugs` set were migrated to `trusted`.
- `admin`: also use the admin area at `/admin`, which lists every URL with search and filters, and `/admin/users`, which manages users and their roles. The area returns 404 to everyone else, and its remote functions return 403.

Banning is separate from the role (`users.is_banned`), so unbanning restores whatever the user could do before. A banned user loses every permission above, so they can't create URLs; if they sign in again they only see a notice that they're banned. Banning someone signs them out, soft-deletes all of their active URLs, and evicts those links from the cache, so they stop redirecting right away. Unbanning does not restore the deleted URLs. Admins can't ban themselves or other admins, and can't change their own role, so demote an admin first if they need to be banned.

Role and ban changes apply on the user's next request; they don't need to sign in again.

The first admin has to be promoted with SQL. On the VPS, run `sudo -u postgres psql -d url-shortener` and then:

```sql
update users set role = 'admin' where discord_id = '<your Discord user ID>';
```

Your Discord user ID is under User Settings, Advanced, with Developer Mode on: right-click your name and choose Copy User ID. After that, promote other admins from `/admin/users`.

`users.is_allowed_custom_slugs` is no longer read. It stays in the schema so the previous blue/green color keeps working during a deploy and after a rollback. Drop it in a later release, once this one is live.

## Building

To create a production version of your app:

```bash
npm run build
```

You can preview the production build with `npm run preview`.

> To deploy your app, you may need to install an [adapter](https://kit.svelte.dev/docs/adapters) for your target environment.
