#!/usr/bin/env bash
set -Eeuo pipefail

# TODO: override these with your own environment values before running.
PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
BACKUP_LOCATION="${BACKUP_LOCATION:-your-source-region}"
SOURCE_LOCATION="${SOURCE_LOCATION:-your-source-zone}"
SOURCE_CLUSTER="${SOURCE_CLUSTER:-your-source-gke-cluster}"
BACKUP_PLAN="${BACKUP_PLAN:-your-backup-plan}"
BACKUP_NAME="${1:-${BACKUP_NAME:-source-backup-$(date -u +%Y%m%d-%H%M%S)}}"

SOURCE_CLUSTER_RESOURCE="projects/${PROJECT_ID}/locations/${SOURCE_LOCATION}/clusters/${SOURCE_CLUSTER}"

if ! command -v gcloud >/dev/null 2>&1; then
  echo "gcloud is required but was not found in PATH" >&2
  exit 1
fi

if ! gcloud beta container backup-restore backup-plans describe "${BACKUP_PLAN}" \
  --project="${PROJECT_ID}" \
  --location="${BACKUP_LOCATION}" >/dev/null 2>&1; then
  echo "Creating backup plan ${BACKUP_PLAN} for ${SOURCE_CLUSTER_RESOURCE}..."
  gcloud beta container backup-restore backup-plans create "${BACKUP_PLAN}" \
    --project="${PROJECT_ID}" \
    --location="${BACKUP_LOCATION}" \
    --cluster="${SOURCE_CLUSTER_RESOURCE}" \
    --all-namespaces \
    --include-secrets \
    --include-volume-data
fi

echo "Creating backup ${BACKUP_NAME}..."
gcloud beta container backup-restore backups create "${BACKUP_NAME}" \
  --project="${PROJECT_ID}" \
  --location="${BACKUP_LOCATION}" \
  --backup-plan="${BACKUP_PLAN}"

echo "Backup resource:"
echo "projects/${PROJECT_ID}/locations/${BACKUP_LOCATION}/backupPlans/${BACKUP_PLAN}/backups/${BACKUP_NAME}"
