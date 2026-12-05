variable "project_id" {
  description = "Google Cloud project ID"
  type        = string
  default     = "mini-data-platform-507211"
}

variable "region" {
  description = "Google Cloud region"
  type        = string
  default     = "europe-west4"
}

variable "dataset_id" {
  description = "BigQuery dataset ID"
  type        = string
  default     = "mini_data_platform"
}

variable "developer_email" {
  description = "Google account authorized to impersonate Airflow"
  type        = string
}