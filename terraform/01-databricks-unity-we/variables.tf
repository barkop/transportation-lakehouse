
variable "databricks_account_id" {
  type        = string
  description = "Databricks Account ID (to be found in Account Console)"
  sensitive   = true
}

variable "region" {
  type        = string
  sensitive   = true
}

variable "region_short" {
  type        = string
  sensitive   = true
}


