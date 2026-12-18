#!/usr/bin/env bash
set -euo pipefail

SHA="${1:?Usage: deploy.sh <sha>}"
APP_DIR="/opt/app"
COMPOSE_FILE="docker-compose.prod.yml"
STATE_FILE="$APP_DIR/.current_sha"
BACKUP_DIR="/backups"

cd "$APP_DIR"
mkdir -p "$BACKUP_DIR"

PREV_SHA=""
if [[ -f "$STATE_FILE" ]]; then
  PREV_SHA="$(cat "$STATE_FILE")"
fi

rollback() {
  echo "ERROR: deploy failed for $SHA"
  if [[ -n "$PREV_SHA" ]]; then
    echo "Rolling back to $PREV_SHA..."
    IMAGE_TAG="$PREV_SHA" docker compose -f "$COMPOSE_FILE" up -d --remove-orphans || true
  fi
  exit 1
}

trap rollback ERR

DATE_TAG="$(date +%F_%H-%M-%S)"
docker compose -f "$COMPOSE_FILE" exec -T postgres \
  pg_dump -U "${POSTGRES_USER:-app}" "${POSTGRES_DB:-app}" > "$BACKUP_DIR/db_${DATE_TAG}.sql"

export IMAGE_TAG="$SHA"
docker compose -f "$COMPOSE_FILE" pull

# Замени на свою команду миграций (expand-only), если используешь Alembic/Django
# docker compose -f "$COMPOSE_FILE" run --rm backend alembic upgrade head

docker compose -f "$COMPOSE_FILE" up -d --remove-orphans

OK=0
for i in $(seq 1 10); do
  if curl -fsS "http://127.0.0.1/health" >/dev/null; then
    OK=1
    break
  fi
  echo "Healthcheck attempt $i/10 failed, retrying..."
  sleep 3
done

if [[ "$OK" -ne 1 ]]; then
  rollback
fi

echo "$SHA" > "$STATE_FILE"
docker image prune -f
echo "Deploy OK: $SHA"