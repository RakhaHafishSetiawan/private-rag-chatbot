#!/usr/bin/env bash
set -euo pipefail

# Creates the source-documents bucket in MinIO and uploads public sample documents.
# Requires the MinIO Client (mc) on the host: https://min.io/docs/minio/linux/reference/minio-mc.html
# TODO(author): document/install the mc CLI in docs/03-infrastructure.md.

if [[ ! -f .env ]]; then
  echo "Missing .env. Copy .env.example to .env and fill in values." >&2
  exit 1
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

MINIO_ENDPOINT="${MINIO_ENDPOINT:-http://localhost:9000}"
MINIO_BUCKET="${MINIO_BUCKET:-your-bucket}"
SAMPLE_DOCS_DIR="${SAMPLE_DOCS_DIR:-sample-docs}"
MC_ALIAS="${MC_ALIAS:-localminio}"

if ! command -v mc >/dev/null 2>&1; then
  echo "mc (MinIO Client) is required on PATH." >&2
  exit 1
fi

: "${MINIO_ROOT_USER:?Set MINIO_ROOT_USER in .env}"
: "${MINIO_ROOT_PASSWORD:?Set MINIO_ROOT_PASSWORD in .env}"

if [[ ! -d "${SAMPLE_DOCS_DIR}" ]]; then
  echo "Sample docs directory not found: ${SAMPLE_DOCS_DIR}" >&2
  exit 1
fi

if [[ -z "$(find "${SAMPLE_DOCS_DIR}" -type f -print -quit)" ]]; then
  # TODO(author): add public-domain / open-licensed sample documents to sample-docs/.
  echo "No files found in ${SAMPLE_DOCS_DIR}. Add sample documents first." >&2
  exit 1
fi

mc alias set "${MC_ALIAS}" "${MINIO_ENDPOINT}" "${MINIO_ROOT_USER}" "${MINIO_ROOT_PASSWORD}"
mc mb --ignore-existing "${MC_ALIAS}/${MINIO_BUCKET}"
mc cp --recursive "${SAMPLE_DOCS_DIR}/" "${MC_ALIAS}/${MINIO_BUCKET}/"

echo "Seeded bucket '${MINIO_BUCKET}' from '${SAMPLE_DOCS_DIR}'."
