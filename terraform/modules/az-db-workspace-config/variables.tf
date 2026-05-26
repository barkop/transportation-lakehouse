
variable "environment" {
  type = string
}


variable "uc_metastore_id" {
  type = string
}


variable "dbw_id" {
  type = string  
}


variable "uc_access_connector_uami_principal_id" {
  type = string
}

variable "uc_access_connector_uami_id" {
  type = string
}

variable "uc_access_connector_id" {
  type = string
}


variable "unity_root_container" {
  type = string
}


variable "layers_config" {
  type = object({
    team_name    = string
    catalog_name = string
    access_for = list(string)
    schema_names = map(object({
      container_path    = string
      if_create_subpath = bool
      if_only_select = bool      
    }))
  })
}


variable "region" {
  type = string  
}

variable "workload" {
  type = string
}

variable "region_short" {
  type = string
}

variable "external_location_urls" {
  type        = map(string)
}

variable "dbw_name" {
  type = string  
}
