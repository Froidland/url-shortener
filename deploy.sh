#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

COMPOSE=(docker compose --env-file .env -f docker-compose.deploy.yml)
UPSTREAM_FILE="caddy/upstream.caddy"
HEALTH_TIMEOUT_SECONDS="${HEALTH_TIMEOUT_SECONDS:-180}"
LEGACY_CONTAINER="url-shortener"

log() { printf '[deploy] %s\n' "$*"; }

point_upstream_to() {
	printf 'to app-%s:3000\n' "$1" > "$UPSTREAM_FILE"
}

reload_caddy() {
	"${COMPOSE[@]}" exec -T caddy caddy reload --config /etc/caddy/Caddyfile --force
}

active_color() {
	[[ -f "$UPSTREAM_FILE" ]] || return 0
	if grep -q "app-green" "$UPSTREAM_FILE"; then
		echo green
	elif grep -q "app-blue" "$UPSTREAM_FILE"; then
		echo blue
	fi
}

ACTIVE="$(active_color)"
if [[ "$ACTIVE" == "blue" ]]; then
	TARGET="green"
else
	TARGET="blue"
fi
log "active color: ${ACTIVE:-none} — deploying to app-$TARGET"

mkdir -p caddy
[[ -f "$UPSTREAM_FILE" ]] || point_upstream_to "$TARGET"

log "pulling images"
"${COMPOSE[@]}" pull --quiet "app-$TARGET"

log "starting valkey"
"${COMPOSE[@]}" up -d valkey

log "running migrations"
"${COMPOSE[@]}" run --rm "app-$TARGET" pnpm db:migrate

log "starting app-$TARGET"
"${COMPOSE[@]}" up -d "app-$TARGET"

log "waiting for app-$TARGET to become healthy (timeout: ${HEALTH_TIMEOUT_SECONDS}s)"
container_id="$("${COMPOSE[@]}" ps -q "app-$TARGET")"
deadline=$((SECONDS + HEALTH_TIMEOUT_SECONDS))
while true; do
	status="$(docker inspect --format '{{.State.Health.Status}}' "$container_id")"
	[[ "$status" == "healthy" ]] && break
	if [[ "$status" == "unhealthy" || "$SECONDS" -ge "$deadline" ]]; then
		log "app-$TARGET never became healthy (status: $status) — traffic stays on ${ACTIVE:-none}"
		"${COMPOSE[@]}" logs --no-color --tail 100 "app-$TARGET" || true
		"${COMPOSE[@]}" stop "app-$TARGET"
		exit 1
	fi
	sleep 2
done

log "smoke-testing app-$TARGET before sending traffic"
if ! "${COMPOSE[@]}" exec -T "app-$TARGET" wget -qO- http://127.0.0.1:3000/api/health > /dev/null; then
	log "smoke test failed — traffic stays on ${ACTIVE:-none}"
	"${COMPOSE[@]}" logs --no-color --tail 100 "app-$TARGET" || true
	"${COMPOSE[@]}" stop "app-$TARGET"
	exit 1
fi

if docker container inspect "$LEGACY_CONTAINER" > /dev/null 2>&1; then
	log "removing the legacy $LEGACY_CONTAINER container so caddy can bind 127.0.0.1:4001"
	docker rm -f "$LEGACY_CONTAINER" > /dev/null
fi

log "ensuring caddy is up"
"${COMPOSE[@]}" up -d --remove-orphans caddy

log "flipping traffic to app-$TARGET"
point_upstream_to "$TARGET"
if ! reload_caddy; then
	log "caddy reload failed — reverting upstream to ${ACTIVE:-$TARGET}"
	point_upstream_to "${ACTIVE:-$TARGET}"
	reload_caddy || true
	exit 1
fi

log "pruning unused images"
docker image prune -af > /dev/null

if [[ -n "$ACTIVE" ]]; then
	log "done: app-$TARGET is live, app-$ACTIVE kept warm for rollback"
else
	log "done: app-$TARGET is live"
fi
