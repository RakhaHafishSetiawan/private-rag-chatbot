#!/usr/bin/env bash
set -euo pipefail

# Verifies that the local stack is up. All endpoints are localhost-only.
# TODO(author): confirm endpoints and expected responses against the final compose setup.

if [[ ! -f .env ]]; then
  echo "Missing .env. Copy .env.example to .env and fill in values." >&2
  exit 1
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

: "${POSTGRES_USER:?Set POSTGRES_USER in .env}"
: "${POSTGRES_DB:?Set POSTGRES_DB in .env}"

FAILED=0

check_http() {
  local name="$1" url="$2"
  if curl -fsS --max-time 5 "$url" >/dev/null 2>&1; then
    echo "[ok] ${name}"
  else
    echo "[fail] ${name} (${url})" >&2
    FAILED=1
  fi
}

check_http "n8n" "http://localhost:5678/healthz"
check_http "ollama" "http://localhost:11434/api/tags"
check_http "minio" "http://localhost:9000/minio/health/live"

if docker compose exec -T postgres pg_isready -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" >/dev/null 2>&1; then
  echo "[ok] postgres"
else
  echo "[fail] postgres" >&2
  FAILED=1
fi

if docker compose exec -T postgres psql -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" -tAc \
  "SELECT 1 FROM pg_extension WHERE extname = 'vector';" 2>/dev/null | grep -qx 1; then
  echo "[ok] pgvector extension"
else
  echo "[fail] pgvector extension" >&2
  FAILED=1
fi

exit "${FAILED}"
