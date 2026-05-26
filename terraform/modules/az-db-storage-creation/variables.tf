
variable "environment" {
  type = string
}

variable "all_containers" {
  type = list(string)
}

variable "region" {
  type = string  
}

variable "uc_access_connector_uami_principal_id" {
  type = string
}

variable "workload" {
  type = string
}

variable "region_short" {
  type = string
}
