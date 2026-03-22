#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_DIR="${PROJECT_DIR:-/opt/codex-lb/src}"
COMPOSE_FILE="${COMPOSE_FILE:-deploy/server/docker-compose.server.yml}"
SERVICE_NAME="${SERVICE_NAME:-codex-lb}"
STATE_DIR="${STATE_DIR:-$PROJECT_DIR/deploy/server/.deploy-state}"
HEALTH_URLS="${HEALTH_URLS:-http://127.0.0.1:2455/health http://127.0.0.1:3455/health}"
HEALTH_RETRIES="${HEALTH_RETRIES:-20}"
HEALTH_INTERVAL_SECONDS="${HEALTH_INTERVAL_SECONDS:-2}"

usage() {
  cat <<'EOF'
Usage:
  safe-deploy.sh <new-image>

Example:
  safe-deploy.sh deicer/codex-lb:b699f02

Environment overrides:
  PROJECT_DIR              (default: /opt/codex-lb/src)
  COMPOSE_FILE             (default: deploy/server/docker-compose.server.yml)
  SERVICE_NAME             (default: codex-lb)
  STATE_DIR                (default: /opt/codex-lb/src/deploy/server/.deploy-state)
  HEALTH_URLS              (space-separated URLs)
  HEALTH_RETRIES           (default: 20)
  HEALTH_INTERVAL_SECONDS  (default: 2)
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

NEW_IMAGE="${1:-}"
if [[ -z "$NEW_IMAGE" ]]; then
  usage
  exit 2
fi

COMPOSE_PATH="$PROJECT_DIR/$COMPOSE_FILE"
if [[ ! -f "$COMPOSE_PATH" ]]; then
  echo "compose file not found: $COMPOSE_PATH" >&2
  exit 1
fi

mkdir -p "$STATE_DIR"

PREVIOUS_IMAGE="$(awk '/^[[:space:]]*image:[[:space:]]*/ {print $2; exit}' "$COMPOSE_PATH")"
if [[ -z "$PREVIOUS_IMAGE" ]]; then
  echo "failed to detect current image in $COMPOSE_PATH" >&2
  exit 1
fi

echo "$PREVIOUS_IMAGE" > "$STATE_DIR/last-good-image.txt"

TIMESTAMP="$(date -u +%Y%m%d-%H%M%S)"
BACKUP_PATH="$COMPOSE_PATH.bak-$TIMESTAMP"
cp "$COMPOSE_PATH" "$BACKUP_PATH"

escape_for_sed() {
  printf '%s' "$1" | sed -e 's/[\/&]/\\&/g'
}

NEW_IMAGE_ESCAPED="$(escape_for_sed "$NEW_IMAGE")"
sed -i -E "0,/^[[:space:]]*image:[[:space:]]*.*/s//    image: $NEW_IMAGE_ESCAPED/" "$COMPOSE_PATH"

echo "Deploying image: $NEW_IMAGE"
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
    echo "$NEW_IMAGE" > "$STATE_DIR/last-good-image.txt"
    echo "Deploy success. Health checks passed."
    exit 0
  fi
  sleep "$HEALTH_INTERVAL_SECONDS"
done

echo "Health checks failed. Rolling back to previous compose/image..." >&2
cp "$BACKUP_PATH" "$COMPOSE_PATH"
sudo -n docker compose -f "$COMPOSE_PATH" up -d --force-recreate "$SERVICE_NAME"

if check_health; then
  echo "Rollback completed successfully." >&2
else
  echo "Rollback attempted, but health checks are still failing." >&2
fi

exit 1
