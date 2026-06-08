# Repository Guidelines

## Project Structure & Module Organization

This repository contains Terraform for a Google Cloud GKE failover setup.

- `main.tf` is the root module. It configures the Google provider, GCS backend, locals, and child module calls.
- `variables.tf` defines root input variables. Keep root variable names aligned with module arguments in `main.tf`.
- `terraform.tfvars` supplies environment-specific values, including the GKE subnet and secondary range names. Treat it as sensitive if project, subnet, or account details are private.
- `gke-source/` and `gke-target/` define private GKE clusters using `terraform-google-modules/kubernetes-engine/google//modules/private-cluster`.
- `bastion/` defines the nginx bastion VM, IAM/firewall resources, support manifests in `bastion/config/`, and operational scripts in `bastion/scripts/`.

No dedicated test directory is present.

## Build, Test, and Development Commands

Run commands from the repository root.

- `terraform init` initializes providers, modules, and the GCS backend.
- `terraform fmt -recursive` formats all Terraform files consistently.
- `terraform validate` checks syntax and provider/module configuration.
- `terraform plan -var-file=terraform.tfvars` previews infrastructure changes.
- `terraform apply -var-file=terraform.tfvars` applies approved changes.
- If the provider plugins fail to load during validation, rerun `terraform init` before retrying `validate` or `plan`.

## Coding Style & Naming Conventions

Use standard Terraform formatting from `terraform fmt`. Prefer descriptive snake_case names for variables, locals, resources, and outputs, for example `compute_subnet_name` or `gke_source_pods_range_name`.

Keep module inputs explicit. Avoid duplicating hard-coded values when a root local or variable is clearer. Use comments only for operational context, such as why a CIDR, IAM role, or deletion setting is required.

## Testing Guidelines

At minimum, run:

```sh
terraform fmt -check -recursive
terraform validate
terraform plan -var-file=terraform.tfvars
```

For child module changes, format from the root and validate through a caller configuration. Review plans for destructive actions, public firewall exposure, IAM expansion, and GKE node pool replacement.

## Commit & Pull Request Guidelines

This directory is not currently a Git repository, so no local history is available. Use concise imperative commit subjects such as `Add target GKE subnet variable`.

Pull requests should include the reason for the change, affected modules, validation commands run, and the important `terraform plan` summary. Link issues or tickets when available. Do not paste secrets or full state output.

## Security & Configuration Tips

Do not commit Terraform state files, service account keys, kubeconfigs, or private plan files. Keep backend bucket and project changes deliberate, since they affect where state is stored and which GCP project receives resources.
