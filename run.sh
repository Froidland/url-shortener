#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

COMPOSE_FILE=docker/docker-compose.dev.yml
DUMPS_DIR=docker/out
SERVICES=(app database valkey)
MENU=(
	'Run app'
	'Run migrations'
	'Generate migration'
	'Open psql shell'
	'Run a pnpm command'
	'Reset local database'
	'Export local database'
	'Restore local database'
	'Rebuild images'
	'Clean restart'
	'Exit'
)

if [[ -f docker/.env ]]; then
	set -a
	# shellcheck source=/dev/null
	source docker/.env
	set +a
fi
DATABASE_NAME=${DATABASE_NAME:-url_shortener}

info() { gum style --foreground 4 "$*"; }
warn() { gum style --foreground 3 "$*"; }
error() { gum style --foreground 1 "$*" >&2; }

compose() { docker compose -f "$COMPOSE_FILE" "$@"; }

# Installs first so a lockfile change since the image was built doesn't break the command, and
# syncs because drizzle-kit reads tsconfig.json, which extends the generated `$app/tsconfig`.
pnpm_run() {
	compose run --rm app sh -c 'pnpm install --frozen-lockfile --silent && pnpm exec svelte-kit sync && exec pnpm "$@"' pnpm "$@"
}

wait_for_database() {
	compose up -d database
	info 'Waiting for the database service...'
	until compose exec -T database pg_isready -U postgres </dev/null >/dev/null 2>&1; do
		sleep 1
	done
}

recreate_database() {
	compose exec -T database dropdb -U postgres --if-exists --force "$DATABASE_NAME"
	compose exec -T database createdb -U postgres "$DATABASE_NAME"
}

run_app() {
	compose up -d
	info "App running at http://localhost:${APP_PORT:-5173}"
	local selected
	selected=$(gum choose --no-limit --header 'Which services do you want to follow? (tab toggles, enter with none selected picks all)' "${SERVICES[@]}")
	local services=("${SERVICES[@]}")
	[[ -n $selected ]] && mapfile -t services <<<"$selected"
	info 'Following logs. Press Ctrl-C to stop the stack.'
	trap ':' INT
	compose logs -f "${services[@]}" || true
	trap - INT
	info 'Stopping the stack...'
	compose stop
	info 'Stack stopped.'
}

run_migrations() {
	pnpm_run db:migrate
}

generate_migration() {
	local name
	name=$(gum input --prompt 'Migration name (optional): ' --placeholder 'add_column')
	if [[ -n $name ]]; then
		pnpm_run db:generate --name "$name"
	else
		pnpm_run db:generate
	fi
}

open_psql() {
	wait_for_database
	compose exec database psql -U postgres -d "$DATABASE_NAME"
}

run_pnpm_command() {
	local raw args
	raw=$(gum input --prompt 'pnpm ' --placeholder 'check')
	read -ra args <<<"$raw"
	[[ ${#args[@]} -eq 0 ]] && return
	pnpm_run "${args[@]}"
}

reset_database() {
	gum confirm "Drop the local $DATABASE_NAME database (all local data is lost) and rerun migrations?" || return 0
	compose stop app
	wait_for_database
	info 'Dropping and recreating the database...'
	recreate_database
	info 'Running migrations...'
	pnpm_run db:migrate
	info "Database $DATABASE_NAME reset. Use 'Run app' to start the stack."
}

export_database() {
	local name
	name=$(gum input --prompt 'Dump file name: ' --value "local-dump-$(date +%Y%m%d-%H%M%S).dump")
	name=$(basename -- "$name")
	if [[ -z $name ]]; then
		warn 'No file name provided. Aborting export.'
		return
	fi
	mkdir -p "$DUMPS_DIR"
	wait_for_database
	info "Exporting $DATABASE_NAME to $DUMPS_DIR/$name..."
	if ! compose exec -T database pg_dump -U postgres --format=custom --no-owner --no-privileges "$DATABASE_NAME" >"$DUMPS_DIR/$name"; then
		rm -f -- "$DUMPS_DIR/$name"
		error 'Export failed.'
		return 1
	fi
	info 'Export finished.'
}

restore_database() {
	local dumps dump
	mapfile -t dumps < <(ls -1t "$DUMPS_DIR"/*.dump 2>/dev/null)
	if [[ ${#dumps[@]} -eq 0 ]]; then
		warn "No dumps found in $DUMPS_DIR. Use 'Export local database' to create one."
		return
	fi
	dump=$(gum choose --header 'Which dump do you want to restore?' "${dumps[@]}" 'Go back')
	[[ $dump == 'Go back' ]] && return
	gum confirm "Drop the local $DATABASE_NAME database and restore it from $dump?" || return 0
	compose stop app
	wait_for_database
	info 'Recreating the database...'
	recreate_database
	info 'Restoring database...'
	if ! compose exec -T database pg_restore -U postgres --dbname="$DATABASE_NAME" --no-owner --no-privileges <"$dump"; then
		warn 'pg_restore reported errors. Review the output above.'
		return
	fi
	info 'Finished restoring the database.'
}

rebuild() {
	compose down
	compose build
	info "Images rebuilt and containers removed (volumes kept). Use 'Run app' to start."
}

clean_restart() {
	gum confirm 'Remove containers and volumes (local database data is lost), then rebuild?' || return 0
	compose down --volumes
	compose build
	info "Clean rebuild finished. Use 'Run app' to start the stack."
}

# Runs an action in a subshell so a failure or Ctrl-C returns to the menu instead of exiting.
run_action() {
	local status
	set +e
	(
		set -e
		"$@"
	)
	status=$?
	set -e
	if [[ $status -eq 130 ]]; then
		echo
		info 'Returning to the menu.'
	elif [[ $status -ne 0 ]]; then
		error "Command failed with exit code $status."
	fi
}

main() {
	local command choice
	for command in docker gum; do
		if ! command -v "$command" >/dev/null; then
			echo "$command is required. Install it and try again." >&2
			exit 1
		fi
	done
	trap ':' INT
	gum style --foreground 4 --bold 'Welcome to the url-shortener local development CLI.'
	while choice=$(gum choose --header 'What would you like to do?' --height "${#MENU[@]}" "${MENU[@]}"); do
		case $choice in
			'Run app') run_action run_app ;;
			'Run migrations') run_action run_migrations ;;
			'Generate migration') run_action generate_migration ;;
			'Open psql shell') run_action open_psql ;;
			'Run a pnpm command') run_action run_pnpm_command ;;
			'Reset local database') run_action reset_database ;;
			'Export local database') run_action export_database ;;
			'Restore local database') run_action restore_database ;;
			'Rebuild images') run_action rebuild ;;
			'Clean restart') run_action clean_restart ;;
			'Exit') break ;;
		esac
	done
	info "Goodbye! Running containers stay up; stop them with 'docker compose -f $COMPOSE_FILE down'."
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
	main
fi
