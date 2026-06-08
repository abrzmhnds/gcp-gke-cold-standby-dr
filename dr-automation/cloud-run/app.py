import json
import os
import re
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


PROJECT_ID = os.environ["PROJECT_ID"]
ARTIFACT_URI = os.environ["ARTIFACT_URI"]
BACKUP_LOCATION = os.environ["BACKUP_LOCATION"]
BACKUP_PLAN = os.environ["BACKUP_PLAN"]
RESTORE_LOCATION = os.environ["RESTORE_LOCATION"]
RESTORE_PLAN = os.environ["RESTORE_PLAN"]
TARGET_LOCATION = os.environ["TARGET_LOCATION"]
TARGET_CLUSTER = os.environ["TARGET_CLUSTER"]
TARGET_TERRAFORM_DIR = os.environ.get("TARGET_TERRAFORM_DIR", "stacks/gke-target")
CLOUD_BUILD_SERVICE_ACCOUNT = os.environ["CLOUD_BUILD_SERVICE_ACCOUNT"]

NAME_RE = re.compile(r"^[a-z][a-z0-9-]{0,62}$")


def metadata_token():
    request = urllib.request.Request(
        "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token",
        headers={"Metadata-Flavor": "Google"},
    )
    with urllib.request.urlopen(request, timeout=10) as response:
        payload = json.loads(response.read().decode("utf-8"))
    return payload["access_token"]


def build_restore_name(backup_name):
    return f"restore-{backup_name}-{time.strftime('%Y%m%d-%H%M%S', time.gmtime())}"[:63]


def restore_build(backup_name, restore_name):
    backup_resource = (
        f"projects/{PROJECT_ID}/locations/{BACKUP_LOCATION}/backupPlans/"
        f"{BACKUP_PLAN}/backups/{backup_name}"
    )
    backup_plan_resource = (
        f"projects/{PROJECT_ID}/locations/{BACKUP_LOCATION}/backupPlans/{BACKUP_PLAN}"
    )
    target_cluster_resource = (
        f"projects/{PROJECT_ID}/locations/{TARGET_LOCATION}/clusters/{TARGET_CLUSTER}"
    )

    verify_and_restore = f"""
set -Eeuo pipefail

gcloud container clusters describe "$_TARGET_CLUSTER" \
  --project="$_PROJECT_ID" \
  --zone="$_TARGET_LOCATION" >/dev/null

gcloud beta container backup-restore backups describe "$_BACKUP_NAME" \
  --project="$_PROJECT_ID" \
  --location="$_BACKUP_LOCATION" \
  --backup-plan="$_BACKUP_PLAN" >/dev/null

if ! gcloud beta container backup-restore restore-plans describe "$_RESTORE_PLAN" \
  --project="$_PROJECT_ID" \
  --location="$_RESTORE_LOCATION" >/dev/null 2>&1; then
  gcloud beta container backup-restore restore-plans create "$_RESTORE_PLAN" \
    --project="$_PROJECT_ID" \
    --location="$_RESTORE_LOCATION" \
    --backup-plan="{backup_plan_resource}" \
    --cluster="{target_cluster_resource}" \
    --namespaced-resource-restore-mode=fail-on-conflict \
    --all-namespaces \
    --cluster-resource-conflict-policy=use-existing-version \
    --cluster-resource-scope-all-group-kinds \
    --volume-data-restore-policy=restore-volume-data-from-backup
fi

gcloud beta container backup-restore restores create "$_RESTORE_NAME" \
  --project="$_PROJECT_ID" \
  --location="$_RESTORE_LOCATION" \
  --restore-plan="$_RESTORE_PLAN" \
  --backup="{backup_resource}"
""".strip()

    return {
        "serviceAccount": CLOUD_BUILD_SERVICE_ACCOUNT,
        "options": {
            "logging": "CLOUD_LOGGING_ONLY",
            "substitutionOption": "ALLOW_LOOSE",
        },
        "timeout": "7200s",
        "substitutions": {
            "_PROJECT_ID": PROJECT_ID,
            "_ARTIFACT_URI": ARTIFACT_URI,
            "_BACKUP_NAME": backup_name,
            "_RESTORE_NAME": restore_name,
            "_BACKUP_LOCATION": BACKUP_LOCATION,
            "_BACKUP_PLAN": BACKUP_PLAN,
            "_RESTORE_LOCATION": RESTORE_LOCATION,
            "_RESTORE_PLAN": RESTORE_PLAN,
            "_TARGET_LOCATION": TARGET_LOCATION,
            "_TARGET_CLUSTER": TARGET_CLUSTER,
            "_TARGET_TERRAFORM_DIR": TARGET_TERRAFORM_DIR,
        },
        "steps": [
            {
                "name": "gcr.io/google.com/cloudsdktool/google-cloud-cli:slim",
                "entrypoint": "bash",
                "args": [
                    "-ec",
                    (
                        'mkdir -p /workspace/dr-source && '
                        'gcloud storage cp "$_ARTIFACT_URI" /workspace/dr-source/source.tar.gz && '
                        'tar -xzf /workspace/dr-source/source.tar.gz -C /workspace/dr-source'
                    ),
                ],
            },
            {
                "name": "hashicorp/terraform:1.10",
                "dir": f"/workspace/dr-source/{TARGET_TERRAFORM_DIR}",
                "args": ["init", "-input=false"],
            },
            {
                "name": "hashicorp/terraform:1.10",
                "dir": f"/workspace/dr-source/{TARGET_TERRAFORM_DIR}",
                "args": [
                    "apply",
                    "-auto-approve",
                    "-input=false",
                    "-var-file=../../terraform.tfvars",
                ],
            },
            {
                "name": "gcr.io/google.com/cloudsdktool/google-cloud-cli:slim",
                "entrypoint": "bash",
                "args": ["-ec", verify_and_restore],
            },
        ],
    }


def create_build(build):
    token = metadata_token()
    request = urllib.request.Request(
        f"https://cloudbuild.googleapis.com/v1/projects/{PROJECT_ID}/builds",
        data=json.dumps(build).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.loads(response.read().decode("utf-8"))


class Handler(BaseHTTPRequestHandler):
    def send_json(self, status, payload):
        body = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/healthz":
            self.send_json(200, {"status": "ok"})
            return
        self.send_json(404, {"error": "not_found"})

    def do_POST(self):
        if self.path != "/restore":
            self.send_json(404, {"error": "not_found"})
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            payload = json.loads(self.rfile.read(length).decode("utf-8"))
        except (ValueError, json.JSONDecodeError):
            self.send_json(400, {"error": "invalid_json"})
            return

        backup_name = str(payload.get("backup_name", "")).strip()
        restore_name = str(payload.get("restore_name", "")).strip()

        if not backup_name:
            self.send_json(400, {"error": "backup_name_required"})
            return
        if not NAME_RE.fullmatch(backup_name):
            self.send_json(400, {"error": "invalid_backup_name"})
            return

        if not restore_name:
            restore_name = build_restore_name(backup_name)
        if not NAME_RE.fullmatch(restore_name):
            self.send_json(400, {"error": "invalid_restore_name"})
            return

        try:
            build = create_build(restore_build(backup_name, restore_name))
        except urllib.error.HTTPError as error:
            details = error.read().decode("utf-8")
            self.send_json(error.code, {"error": "cloud_build_error", "details": details})
            return
        except Exception as error:
            self.send_json(500, {"error": "internal_error", "details": str(error)})
            return

        self.send_json(
            202,
            {
                "build_id": build.get("id"),
                "status": build.get("status"),
                "log_url": build.get("logUrl"),
                "backup_name": backup_name,
                "restore_name": restore_name,
            },
        )


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8080"))
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()
