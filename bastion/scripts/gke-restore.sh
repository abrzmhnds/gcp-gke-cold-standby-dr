#!/usr/bin/env bash
set -Eeuo pipefail

# TODO: override these with your own environment values before running.
PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
BACKUP_LOCATION="${BACKUP_LOCATION:-your-source-region}"
RESTORE_LOCATION="${RESTORE_LOCATION:-your-target-region}"
TARGET_LOCATION="${TARGET_LOCATION:-your-target-zone}"
TARGET_CLUSTER="${TARGET_CLUSTER:-your-target-gke-cluster}"
BACKUP_PLAN="${BACKUP_PLAN:-your-backup-plan}"
RESTORE_PLAN="${RESTORE_PLAN:-your-restore-plan}"
BACKUP_INPUT="${1:-${BACKUP_NAME:-}}"
RESTORE_NAME="${2:-${RESTORE_NAME:-gke-restore-$(date -u +%Y%m%d-%H%M%S)}}"

TARGET_CLUSTER_RESOURCE="projects/${PROJECT_ID}/locations/${TARGET_LOCATION}/clusters/${TARGET_CLUSTER}"
BACKUP_PLAN_RESOURCE="projects/${PROJECT_ID}/locations/${BACKUP_LOCATION}/backupPlans/${BACKUP_PLAN}"

if ! command -v gcloud >/dev/null 2>&1; then
  echo "gcloud is required but was not found in PATH" >&2
  exit 1
fi

if [[ -z "${BACKUP_INPUT}" ]]; then
  BACKUP_INPUT="$(gcloud beta container backup-restore backups list \
    --project="${PROJECT_ID}" \
    --location="${BACKUP_LOCATION}" \
    --backup-plan="${BACKUP_PLAN}" \
    --sort-by='~createTime' \
    --limit=1 \
    --format='value(name)')"
fi

if [[ -z "${BACKUP_INPUT}" ]]; then
  echo "No backup found in plan ${BACKUP_PLAN}; pass a backup name or resource path." >&2
  exit 1
fi

if [[ "${BACKUP_INPUT}" == projects/* ]]; then
  BACKUP_RESOURCE="${BACKUP_INPUT}"
else
  BACKUP_RESOURCE="${BACKUP_PLAN_RESOURCE}/backups/${BACKUP_INPUT}"
fi

if ! gcloud beta container backup-restore restore-plans describe "${RESTORE_PLAN}" \
  --project="${PROJECT_ID}" \
  --location="${RESTORE_LOCATION}" >/dev/null 2>&1; then
  echo "Creating restore plan ${RESTORE_PLAN} for ${TARGET_CLUSTER_RESOURCE}..."
  gcloud beta container backup-restore restore-plans create "${RESTORE_PLAN}" \
    --project="${PROJECT_ID}" \
    --location="${RESTORE_LOCATION}" \
    --backup-plan="${BACKUP_PLAN_RESOURCE}" \
    --cluster="${TARGET_CLUSTER_RESOURCE}" \
    --namespaced-resource-restore-mode=fail-on-conflict \
    --all-namespaces \
    --cluster-resource-conflict-policy=use-existing-version \
    --cluster-resource-scope-all-group-kinds \
    --volume-data-restore-policy=restore-volume-data-from-backup
fi

echo "Creating restore ${RESTORE_NAME} from ${BACKUP_RESOURCE}..."
gcloud beta container backup-restore restores create "${RESTORE_NAME}" \
  --project="${PROJECT_ID}" \
  --location="${RESTORE_LOCATION}" \
  --restore-plan="${RESTORE_PLAN}" \
  --backup="${BACKUP_RESOURCE}"
