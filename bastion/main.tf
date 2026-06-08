resource "google_compute_address" "static_ip" {
  name   = "compute-nginx-ip"
  region = var.region
}

resource "google_service_account" "nginx" {
  account_id   = "compute-nginx-sa"
  display_name = "Compute Nginx Service Account"
}

resource "google_project_service" "gke_backup" {
  project            = var.project_id
  service            = "gkebackup.googleapis.com"
  disable_on_destroy = false
}

resource "google_compute_instance" "nginx" {
  name         = "compute-nginx"
  machine_type = "e2-micro"
  zone         = var.zone

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  network_interface {
    subnetwork = var.subnet_name

    access_config {
      nat_ip = google_compute_address.static_ip.address
    }
  }

  tags = ["http-server", "https-server", "compute-iap"]

  scheduling {
    provisioning_model = "SPOT"
    automatic_restart  = false
    preemptible        = true
  }

  metadata_startup_script = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y nginx
    systemctl enable nginx
    systemctl start nginx

    mkdir -p /opt/bastion/config /opt/bastion/scripts

    cat > /opt/bastion/config/net-tools.yaml <<'NET_TOOLS_YAML'
${file("${path.module}/config/net-tools.yaml")}
NET_TOOLS_YAML

    cat > /opt/bastion/config/nonmasq.properties <<'NONMASQ_PROPERTIES'
${file("${path.module}/config/nonmasq.properties")}
NONMASQ_PROPERTIES

    cat > /opt/bastion/config/nginx-gke-source.yaml <<'NGINX_GKE_SOURCE_YAML'
${file("${path.module}/config/nginx-gke-source.yaml")}
NGINX_GKE_SOURCE_YAML

    cat > /opt/bastion/scripts/gke-backup.sh <<'GKE_BACKUP_SH'
${file("${path.module}/scripts/gke-backup.sh")}
GKE_BACKUP_SH

    cat > /opt/bastion/scripts/gke-restore.sh <<'GKE_RESTORE_SH'
${file("${path.module}/scripts/gke-restore.sh")}
GKE_RESTORE_SH

    chmod +x /opt/bastion/scripts/gke-backup.sh /opt/bastion/scripts/gke-restore.sh

    # Install kubectl
    curl -fsSL https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl -o /usr/local/bin/kubectl
    chmod +x /usr/local/bin/kubectl

    # Install gke-gcloud-auth-plugin (required for kubectl to work with GKE)
    curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg | gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg
    echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" | tee /etc/apt/sources.list.d/google-cloud-sdk.list
    apt-get update
    apt-get install -y google-cloud-sdk-gke-gcloud-auth-plugin
  EOF

  service_account {
    email  = google_service_account.nginx.email
    scopes = ["cloud-platform"]
  }

  deletion_protection = false
}

resource "google_project_iam_member" "container_developer" {
  project = var.project_id
  role    = "roles/container.developer"
  member  = "serviceAccount:${google_service_account.nginx.email}"
}

resource "google_project_iam_member" "gke_backup_editor" {
  project = var.project_id
  role    = "roles/gkebackup.editor"
  member  = "serviceAccount:${google_service_account.nginx.email}"
}

resource "google_compute_firewall" "http" {
  name    = "compute-nginx-allow-http"
  network = var.network_name

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["http-server"]
}

resource "google_compute_firewall" "https" {
  name    = "compute-nginx-allow-https"
  network = var.network_name

  allow {
    protocol = "tcp"
    ports    = ["443"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["https-server"]
}
