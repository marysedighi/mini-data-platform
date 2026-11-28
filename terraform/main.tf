resource "google_bigquery_dataset" "mini_data_platform" {
  dataset_id = var.dataset_id
  project    = var.project_id
  location   = var.region

  # 60-day expiration required by BigQuery Sandbox
  default_partition_expiration_ms = 5184000000
  default_table_expiration_ms     = 5184000000

  # Prevent deletion of a dataset that contains tables
  delete_contents_on_destroy = false

  # Protect the dataset from accidental destruction
  lifecycle {
    prevent_destroy = true
  }
}

resource "google_bigquery_table" "products" {
  project    = var.project_id
  dataset_id = google_bigquery_dataset.mini_data_platform.dataset_id
  table_id   = "products"

  deletion_protection = true

  schema = jsonencode([
    { name = "product_id", type = "INTEGER", mode = "REQUIRED" },
    { name = "name", type = "STRING", mode = "REQUIRED" },
    { name = "category", type = "STRING", mode = "REQUIRED" },
    { name = "price", type = "FLOAT", mode = "REQUIRED" },
    { name = "rating_score", type = "FLOAT", mode = "NULLABLE" },
    { name = "rating_count", type = "INTEGER", mode = "NULLABLE" },
    {
      name                   = "loaded_at"
      type                   = "TIMESTAMP"
      mode                   = "NULLABLE"
      defaultValueExpression = "CURRENT_TIMESTAMP()"
    }
  ])
}

resource "google_bigquery_table" "users" {
  project    = var.project_id
  dataset_id = google_bigquery_dataset.mini_data_platform.dataset_id
  table_id   = "users"

  deletion_protection = true

  schema = jsonencode([
    { name = "user_id", type = "INTEGER", mode = "REQUIRED" },
    { name = "name", type = "STRING", mode = "REQUIRED" },
    { name = "email", type = "STRING", mode = "REQUIRED" },
    { name = "city", type = "STRING", mode = "NULLABLE" },
    { name = "street", type = "STRING", mode = "NULLABLE" },
    { name = "zipcode", type = "STRING", mode = "NULLABLE" },
    { name = "phone", type = "STRING", mode = "NULLABLE" },
    { name = "loaded_at", type = "TIMESTAMP", mode = "NULLABLE", defaultValueExpression = "CURRENT_TIMESTAMP()" }
  ])
}

resource "google_bigquery_table" "orders" {
  project    = var.project_id
  dataset_id = google_bigquery_dataset.mini_data_platform.dataset_id
  table_id   = "orders"

  deletion_protection = true

  schema = jsonencode([
    { name = "order_id", type = "INTEGER", mode = "REQUIRED" },
    { name = "user_id", type = "INTEGER", mode = "REQUIRED" },
    { name = "product_id", type = "INTEGER", mode = "REQUIRED" },
    { name = "quantity", type = "INTEGER", mode = "REQUIRED" },
    { name = "order_date", type = "TIMESTAMP", mode = "NULLABLE" },
    {
      name                   = "loaded_at"
      type                   = "TIMESTAMP"
      mode                   = "NULLABLE"
      defaultValueExpression = "CURRENT_TIMESTAMP()"
    }
  ])
}