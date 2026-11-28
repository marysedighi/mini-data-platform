# BigQuery dataset ID
output "dataset_id" {
  description = "BigQuery dataset ID"
  value       = google_bigquery_dataset.mini_data_platform.dataset_id
}

# BigQuery dataset location
output "dataset_location" {
  description = "BigQuery dataset location"
  value       = google_bigquery_dataset.mini_data_platform.location
}

# Managed BigQuery raw tables
output "table_ids" {
  description = "BigQuery raw table IDs"
  value = [
    google_bigquery_table.products.table_id,
    google_bigquery_table.users.table_id,
    google_bigquery_table.orders.table_id
  ]
}