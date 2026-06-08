# GCP GKE Failover

Terraform and helper scripts for a Google Cloud disaster recovery experiment using GKE, Backup for GKE, Cloud Run, Cloud Build, and GCS.

The implementation uses a **cold standby** target:

- The source GKE cluster is managed by the root Terraform stack.
- The target GKE cluster has its own Terraform state path under `stacks/gke-target/`.
- Backup for GKE stores application backups from the source cluster.
- A manual Cloud Run request starts a Cloud Build job.
- Cloud Build downloads a Terraform artifact from GCS, provisions the target cluster, and restores the selected backup.

## Repository Layout

- `main.tf`, `variables.tf`: root stack for source GKE and bastion.
- `gke-source/`: reusable source GKE module.
- `gke-target/`: reusable target GKE module.
- `stacks/gke-target/`: separate root stack for the cold-standby target state.
- `dr-automation/`: Cloud Run restore trigger, Cloud Build IAM, artifact bucket, and automation Terraform.
- `scripts/`: local packaging and restore trigger helpers.
- `bastion/scripts/`: Backup for GKE backup and direct restore helpers.

## Required Configuration

Copy the example tfvars files and replace every TODO value with your own project, network, subnet, secondary ranges, buckets, regions, zones, image URI, and IAM members.

```sh
cp terraform.tfvars.example terraform.tfvars
cp dr-automation/terraform.tfvars.example dr-automation/terraform.tfvars
```

Also update the backend bucket placeholders in:

- `main.tf`
- `stacks/gke-target/main.tf`
- `dr-automation/main.tf`

Each backend should use your own GCS Terraform state bucket.

## State Layout

Root stack:

```text
bucket: your-terraform-state-bucket
prefix: gke-failover/
```

Target stack:

```text
bucket: your-terraform-state-bucket
prefix: gke-failover/gke-target/
```

DR automation stack:

```text
bucket: your-terraform-state-bucket
prefix: gke-failover/dr-automation/
```

Keeping these states separate lets the restore workflow create and destroy the target cluster without touching source or automation resources.

## Run Order

1. Configure `terraform.tfvars`.
2. Create the source GKE stack.
3. Create a Backup for GKE backup.
4. Build and push the Cloud Run restore trigger image.
5. Configure and apply `dr-automation/`.
6. Upload the target Terraform artifact to GCS.
7. Trigger restore manually with a backup name.
8. Destroy the source or target stack when your drill is complete.

## Create Source GKE

From the repository root:

```sh
terraform init
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

Verify with your own project and cluster values:

```sh
gcloud container clusters describe your-source-gke-cluster \
  --project=your-gcp-project-id \
  --zone=your-source-zone
```

## Create Source Backup

Run the backup helper with your environment values:

```sh
PROJECT_ID=your-gcp-project-id \
BACKUP_LOCATION=your-source-region \
SOURCE_LOCATION=your-source-zone \
SOURCE_CLUSTER=your-source-gke-cluster \
BACKUP_PLAN=your-backup-plan \
bash bastion/scripts/gke-backup.sh your-backup-name
```

List backups:

```sh
gcloud beta container backup-restore backups list \
  --project=your-gcp-project-id \
  --location=your-source-region \
  --backup-plan=your-backup-plan \
  --sort-by='~createTime' \
  --format='table(name,createTime,state)'
```

## Provision DR Automation

Create or reuse an Artifact Registry Docker repository:

```sh
gcloud artifacts repositories create dr \
  --project=your-gcp-project-id \
  --repository-format=docker \
  --location=your-region
```

Build and push the Cloud Run trigger image:

```sh
gcloud builds submit dr-automation/cloud-run \
  --tag your-region-docker.pkg.dev/your-gcp-project-id/dr/gke-restore-trigger:latest
```

Set that image in `dr-automation/terraform.tfvars`:

```hcl
cloud_run_image = "your-region-docker.pkg.dev/your-gcp-project-id/dr/gke-restore-trigger:latest"

cloud_run_invoker_members = [
  "user:your-email@example.com"
]
```

Provision the automation stack:

```sh
cd dr-automation
terraform init
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
terraform output restore_trigger_url
cd ..
```

This creates the Cloud Run restore trigger, Cloud Build execution service account, IAM bindings, required APIs, and artifact bucket.

## Upload Target Terraform Artifact

Run this after target Terraform code changes:

```sh
ARTIFACT_URI=gs://your-dr-artifact-bucket/gke-target/latest.tar.gz \
bash scripts/package-gke-target-artifact.sh
```

The artifact contains:

- `stacks/gke-target/`
- `gke-target/`
- your local `terraform.tfvars`

Do not commit `terraform.tfvars`; it is intentionally ignored.

## Restore To Cold-Standby Target

Use only the backup name, not the full Backup for GKE resource URL:

```sh
PROJECT_ID=your-gcp-project-id \
bash scripts/trigger-gke-restore.sh your-backup-name
```

The restore trigger flow is:

```text
operator
  -> Cloud Run /restore
  -> Cloud Build
  -> download GCS Terraform artifact
  -> terraform apply stacks/gke-target
  -> create or reuse restore plan
  -> restore selected Backup for GKE backup
```

Monitor Cloud Build:

```sh
gcloud builds list --project=your-gcp-project-id --limit=5
```

Verify target cluster:

```sh
gcloud container clusters describe your-target-gke-cluster \
  --project=your-gcp-project-id \
  --zone=your-target-zone
```

## Destroy Source GKE Only

Use targeted destroy to remove source GKE while keeping bastion and other root resources:

```sh
terraform init
terraform plan -destroy -target=module.gke_source -var-file=terraform.tfvars
terraform destroy -target=module.gke_source -var-file=terraform.tfvars
```

## Destroy Target After Drill

Only run this after failback or after a DR drill is complete:

```sh
cd stacks/gke-target
terraform init
terraform destroy -var-file=../../terraform.tfvars
cd ../..
```

## Destroy DR Automation

Only run this when the Cloud Run restore trigger, artifact bucket, and DR IAM resources are no longer needed.

The artifact bucket must be empty before Terraform can delete it. Remove objects manually if needed, then run:

```sh
cd dr-automation
terraform init
terraform plan -destroy -var-file=terraform.tfvars
terraform destroy -var-file=terraform.tfvars
cd ..
```

## Notes

- Existing Backup for GKE backups remain after the source cluster is destroyed.
- The Cloud Run restore service requires `backup_name`; it does not restore the latest backup automatically.
- The target cluster remains running after restore until `stacks/gke-target` is destroyed.
- Cold standby reduces cost but increases RTO because the target cluster is provisioned during recovery.
- Warm standby improves RTO but costs more because target capacity is already running.
