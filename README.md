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

## Building

To create a production version of your app:

```bash
npm run build
```

You can preview the production build with `npm run preview`.

> To deploy your app, you may need to install an [adapter](https://kit.svelte.dev/docs/adapters) for your target environment.
