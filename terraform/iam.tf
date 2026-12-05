# Dedicated service account for the Airflow ETL pipeline
resource "google_service_account" "airflow" {
  project      = var.project_id
  account_id   = "airflow-etl"
  display_name = "Airflow ETL Service Account"
  description  = "Identity for Airflow BigQuery operations"
}

# Allow airflow to execute BigQuery jobs
resource "google_project_iam_member" "airflow_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.airflow.email}"
}

# Allow airflow to manage data within the dataset
resource "google_bigquery_dataset_iam_member" "airflow_data_editor" {
  project    = var.project_id
  dataset_id = google_bigquery_dataset.mini_data_platform.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:${google_service_account.airflow.email}"
}

# allow the developer to impersonate the Airflow service account
resource "google_service_account_iam_member" "developer_impersonate_airflow" {
  service_account_id = google_service_account.airflow.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "user:${var.developer_email}"
}
