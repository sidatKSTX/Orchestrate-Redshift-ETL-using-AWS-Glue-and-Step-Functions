resource "random_id" "deployment_suffix" {
  byte_length = 4
}

locals {
  unique_postfix = "${random_id.deployment_suffix.hex}"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "notification_email" {
  description = "Email address for ETL notifications"
  type        = string
  default     = "dataengineer3434@gmail.com"
}

variable "database_name" {
  description = "Redshift database name"
  type        = string
  default     = "mydatabase"
}

variable "master_username" {
  description = "Redshift master username"
  type        = string
  default     = "adminuser"
}

variable "master_password" {
  description = "Redshift master password"
  type        = string
  default     = "YourStrongPassword123!"
  sensitive   = true
}