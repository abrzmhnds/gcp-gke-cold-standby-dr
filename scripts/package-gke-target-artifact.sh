#!/usr/bin/env bash
set -Eeuo pipefail

# TODO: replace with your own artifact bucket or set ARTIFACT_URI before running.
ARTIFACT_URI="${ARTIFACT_URI:-gs://your-dr-artifact-bucket/gke-target/latest.tar.gz}"
TMP_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

if ! command -v gcloud >/dev/null 2>&1; then
  echo "gcloud is required but was not found in PATH" >&2
  exit 1
fi

mkdir -p "${TMP_DIR}/gke-failover"

if [[ ! -f terraform.tfvars ]]; then
  echo "terraform.tfvars is required for the target artifact." >&2
  echo "Copy terraform.tfvars.example to terraform.tfvars and replace the TODO values first." >&2
  exit 1
fi

cp -R stacks "${TMP_DIR}/gke-failover/stacks"
cp -R gke-target "${TMP_DIR}/gke-failover/gke-target"
cp terraform.tfvars "${TMP_DIR}/gke-failover/terraform.tfvars"

find "${TMP_DIR}/gke-failover" -name ".terraform" -type d -prune -exec rm -rf {} +
find "${TMP_DIR}/gke-failover" -name ".terraform.lock.hcl" -type f -delete

tar -C "${TMP_DIR}/gke-failover" -czf "${TMP_DIR}/gke-target.tar.gz" .
gcloud storage cp "${TMP_DIR}/gke-target.tar.gz" "${ARTIFACT_URI}"

echo "Uploaded ${ARTIFACT_URI}"
