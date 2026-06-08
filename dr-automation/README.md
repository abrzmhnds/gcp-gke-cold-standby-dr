# DR Automation

This stack deploys an IAM-protected Cloud Run service that starts a Cloud Build restore job.

The restore job downloads the target Terraform artifact from:

```text
gs://your-dr-artifact-bucket/gke-target/latest.tar.gz
```

Then it creates the cold-standby target cluster and restores the selected Backup for GKE backup.

## Build and Deploy the Cloud Run Image

Create or reuse an Artifact Registry Docker repository first. Example:

```sh
gcloud artifacts repositories create dr \
  --project=your-gcp-project-id \
  --repository-format=docker \
  --location=your-region
```

Then build the trigger image and push it to that repository:

```sh
gcloud builds submit dr-automation/cloud-run \
  --tag your-region-docker.pkg.dev/your-gcp-project-id/dr/gke-restore-trigger:latest
```

Pass that image to this Terraform stack as `cloud_run_image`.

## Upload the Target Terraform Artifact

From the repository root:

```sh
bash scripts/package-gke-target-artifact.sh
```

## Trigger a Restore

Call the Cloud Run service with an IAM identity that has `roles/run.invoker`:

```sh
curl -X POST "${RESTORE_TRIGGER_URL}/restore" \
  -H "Authorization: Bearer $(gcloud auth print-identity-token)" \
  -H "Content-Type: application/json" \
  -d '{"backup_name":"gke-source-20260529-030000"}'
```

`backup_name` is converted internally to:

```text
projects/your-gcp-project-id/locations/your-source-region/backupPlans/your-backup-plan/backups/BACKUP_NAME
```
