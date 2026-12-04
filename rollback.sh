#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

COMPOSE=(docker compose --env-file .env -f docker-compose.deploy.yml)
UPSTREAM_FILE="caddy/upstream.caddy"

log() { printf '[rollback] %s\n' "$*"; }

active_color() {
	[[ -f "$UPSTREAM_FILE" ]] || return 0
	if grep -q "app-green" "$UPSTREAM_FILE"; then
		echo green
	elif grep -q "app-blue" "$UPSTREAM_FILE"; then
		echo blue
	fi
}

ACTIVE="$(active_color)"
if [[ -z "$ACTIVE" ]]; then
	log "no active color found in $UPSTREAM_FILE — nothing to roll back"
	exit 1
fi
if [[ "$ACTIVE" == "blue" ]]; then
	PREVIOUS="green"
else
	PREVIOUS="blue"
fi

container_id="$("${COMPOSE[@]}" ps -q "app-$PREVIOUS")"
if [[ -z "$container_id" ]]; then
	log "app-$PREVIOUS is not running — redeploy a previous image SHA instead"
	exit 1
fi

status="$(docker inspect --format '{{.State.Health.Status}}' "$container_id")"
if [[ "$status" != "healthy" ]]; then
	log "app-$PREVIOUS is $status, refusing to send it traffic — redeploy a previous image SHA instead"
	exit 1
fi

previous_image="$(docker inspect --format '{{.Config.Image}}' "$container_id")"

log "flipping traffic back to app-$PREVIOUS ($previous_image)"
printf 'to app-%s:3000\n' "$PREVIOUS" > "$UPSTREAM_FILE"
"${COMPOSE[@]}" exec -T caddy caddy reload --config /etc/caddy/Caddyfile --force

sed -i "s|^IMAGE=.*|IMAGE=$previous_image|" .env

log "done: app-$PREVIOUS is live, app-$ACTIVE left running for inspection"
