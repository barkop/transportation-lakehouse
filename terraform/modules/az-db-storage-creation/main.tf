
####################################################################################
#######     RESOURCE GROUP FOR PROJECT ARTEFACTS + ADLS FOR DATABRICKS
####################################################################################

resource "azurerm_resource_group" "bricks" {
  name      = "rg-${var.workload}-${var.environment}"
  location  = var.region
}


resource "azurerm_storage_account" "adls" {
  name                     = "st${var.workload}${var.environment}${var.region_short}bricks"
  resource_group_name      = azurerm_resource_group.bricks.name
  location                 = azurerm_resource_group.bricks.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  account_kind             = "StorageV2"          # requiered for ADLS Gen2
  is_hns_enabled           = true                 # hierarchical namespace (HDFS)

  allow_nested_items_to_be_public = false

}


resource "azurerm_storage_container" "cont" {
  for_each =  toset(var.all_containers)
  name                  = each.key
  storage_account_id    = azurerm_storage_account.adls.id
  container_access_type = "private"
}


####################################################################################
#######     ROLE BASED ACCESS FOR UNITY CATALOG CONNECTOR AND FOR ME
####################################################################################

data "azurerm_client_config" "current" {}


resource "azurerm_role_assignment" "me_to_adls" {
  scope                = azurerm_storage_account.adls.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id

}


resource "azurerm_role_assignment" "uc_connector_to_adls" {
  scope                = azurerm_storage_account.adls.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.uc_access_connector_uami_principal_id
}


resource "time_sleep" "wait_for_access_connector_uami_to_adls" {    # for the databricks_external_location benefit (created in next module)
  depends_on = [ azurerm_role_assignment.uc_connector_to_adls ]
  
  create_duration = "60s"
}
