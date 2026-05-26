
####################################################################################
#######     AZURE DATA FACTORY
####################################################################################


resource "azurerm_data_factory" "adf" {
    resource_group_name     = var.rg_name
    location                = var.region
    name                    = "adf-${var.workload}-${var.environment}-${var.region_short}-001"
  identity {
    type = "SystemAssigned"
  }
}


####################################################################################
#######     KEY VAULT
####################################################################################


data "azurerm_client_config" "current" {}


resource "azurerm_key_vault" "kv" {
  resource_group_name     = var.rg_name
  location                = var.region
  name                        = "kv-${var.workload}-${var.environment}-${var.region_short}-001"
  enabled_for_disk_encryption = true
  tenant_id                   = data.azurerm_client_config.current.tenant_id
  soft_delete_retention_days  = 7
  purge_protection_enabled    = false
  
  sku_name = "standard"

}


####################################################################################
#######  KEY VAULT AND STORAGE ACCESS FOR ADF
####################################################################################



resource "azurerm_role_assignment" "adf_to_kv" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = azurerm_data_factory.adf.identity[0].principal_id
}



resource "azurerm_role_assignment" "adf_to_adls" {
  scope                = var.adls_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_data_factory.adf.identity[0].principal_id
}


resource "time_sleep" "wait_for_adf_mi_to_adls" { 
  depends_on = [ azurerm_role_assignment.adf_to_adls ]
  
  create_duration = "60s"
}




