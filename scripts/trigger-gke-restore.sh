#!/usr/bin/env bash
set -Eeuo pipefail

# TODO: set PROJECT_ID to your Google Cloud project before running.
PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
BACKUP_NAME="${1:-${BACKUP_NAME:-}}"

if [[ -z "${BACKUP_NAME}" ]]; then
  echo "Usage: PROJECT_ID=your-gcp-project-id $0 your-backup-name" >&2
  echo "Only pass the backup name, not the full Backup for GKE resource path." >&2
  exit 1
fi

if [[ "${PROJECT_ID}" == "your-gcp-project-id" ]]; then
  echo "Set PROJECT_ID to your Google Cloud project before running." >&2
  exit 1
fi

if ! command -v terraform >/dev/null 2>&1; then
  echo "terraform is required but was not found in PATH" >&2
  exit 1
fi

if ! command -v gcloud >/dev/null 2>&1; then
  echo "gcloud is required but was not found in PATH" >&2
  exit 1
fi

RESTORE_TRIGGER_URL="$(terraform -chdir=dr-automation output -raw restore_trigger_url)"

echo "Triggering restore for backup ${BACKUP_NAME}..."
curl -fsS -X POST "${RESTORE_TRIGGER_URL}/restore" \
  -H "Authorization: Bearer $(gcloud auth print-identity-token)" \
  -H "Content-Type: application/json" \
  -d "{\"backup_name\":\"${BACKUP_NAME}\"}"

echo
echo "Recent Cloud Build jobs:"
gcloud builds list --project="${PROJECT_ID}" --limit=5
