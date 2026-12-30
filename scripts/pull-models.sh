#!/usr/bin/env bash
set -euo pipefail

# Pulls the chat and embedding models into the running Ollama container.
# Model tags come from the exported workflow JSON:
#   - chat model: granite4:1b (unquantized, per author)
#   - embedding model: nomic-embed-text:latest

CHAT_MODEL="${CHAT_MODEL:-granite4:1b}"
EMBED_MODEL="${EMBED_MODEL:-nomic-embed-text:latest}"

if ! command -v docker >/dev/null 2>&1; then
  echo "docker is required" >&2
  exit 1
fi

echo "Pulling chat model: ${CHAT_MODEL}"
docker compose exec -T ollama ollama pull "${CHAT_MODEL}"

echo "Pulling embedding model: ${EMBED_MODEL}"
docker compose exec -T ollama ollama pull "${EMBED_MODEL}"

echo "Models pulled."
docker compose exec -T ollama ollama list
