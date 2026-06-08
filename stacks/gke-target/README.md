# GKE Target Stack

This root manages only the cold-standby target cluster state.

Backend:

```text
bucket: your-terraform-state-bucket
prefix: gke-failover/gke-target/
```

The repository root no longer calls `module "gke_target"`. If target resources already exist in the old root state, migrate or remove that state ownership before applying the old root again. Otherwise Terraform will plan to destroy resources that are no longer in the old root configuration.

For cold standby, this stack is normally destroyed or empty. During DR restore, Cloud Build runs:

```sh
terraform init
terraform apply -auto-approve -var-file=../../terraform.tfvars
```

After failback or a completed drill, destroy only this stack when the target cluster is no longer needed:

```sh
terraform destroy -var-file=../../terraform.tfvars
```
