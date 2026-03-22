#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_DIR="${PROJECT_DIR:-/opt/codex-lb/src}"
COMPOSE_FILE="${COMPOSE_FILE:-deploy/server/docker-compose.server.yml}"
SERVICE_NAME="${SERVICE_NAME:-codex-lb}"
STATE_DIR="${STATE_DIR:-$PROJECT_DIR/deploy/server/.deploy-state}"
HEALTH_URLS="${HEALTH_URLS:-http://127.0.0.1:2455/health http://127.0.0.1:3455/health}"
HEALTH_RETRIES="${HEALTH_RETRIES:-20}"
HEALTH_INTERVAL_SECONDS="${HEALTH_INTERVAL_SECONDS:-2}"

COMPOSE_PATH="$PROJECT_DIR/$COMPOSE_FILE"
STATE_FILE="$STATE_DIR/last-good-image.txt"

if [[ ! -f "$COMPOSE_PATH" ]]; then
  echo "compose file not found: $COMPOSE_PATH" >&2
  exit 1
fi

TARGET_IMAGE="${1:-}"
if [[ -z "$TARGET_IMAGE" ]]; then
  if [[ ! -f "$STATE_FILE" ]]; then
    echo "state file not found and no image provided: $STATE_FILE" >&2
    exit 1
  fi
  TARGET_IMAGE="$(tr -d '\r\n' < "$STATE_FILE")"
fi

if [[ -z "$TARGET_IMAGE" ]]; then
  echo "target image is empty" >&2
  exit 1
fi

TIMESTAMP="$(date -u +%Y%m%d-%H%M%S)"
cp "$COMPOSE_PATH" "$COMPOSE_PATH.bak-$TIMESTAMP"

escape_for_sed() {
  printf '%s' "$1" | sed -e 's/[\/&]/\\&/g'
}

TARGET_IMAGE_ESCAPED="$(escape_for_sed "$TARGET_IMAGE")"
sed -i -E "0,/^[[:space:]]*image:[[:space:]]*.*/s//    image: $TARGET_IMAGE_ESCAPED/" "$COMPOSE_PATH"

echo "Rolling back to image: $TARGET_IMAGE"
sudo -n docker compose -f "$COMPOSE_PATH" up -d --force-recreate "$SERVICE_NAME"

check_health() {
  local url
  for url in $HEALTH_URLS; do
    if ! curl -fsS --max-time 3 "$url" >/dev/null; then
      return 1
    fi
  done
  return 0
}

for ((attempt = 1; attempt <= HEALTH_RETRIES; attempt++)); do
  if check_health; then
    echo "Rollback success. Health checks passed."
    exit 0
  fi
  sleep "$HEALTH_INTERVAL_SECONDS"
done

echo "Rollback finished, but health checks are still failing." >&2
exit 1
