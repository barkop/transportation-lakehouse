
# Outputs
output "uc_access_connector_id" {
  value       = azurerm_databricks_access_connector.unity.id
  description = "ID Access Connectora do użycia w środowiskach"
  sensitive   = true
}


output "metastore_storage_account_url" {
  value       = "abfss://${azurerm_storage_container.unity.name}@${azurerm_storage_account.unity.name}.dfs.core.windows.net/"
  description = "URL Storage Account dla Unity Catalog (West Europe)"
  sensitive   = true
}


# W projekcie unity-catalog
output "databricks_account_id" {
  value       = var.databricks_account_id
  description = "Databricks Account ID"
  sensitive   = true
}


output "uc_metastore_id" {
  value = databricks_metastore.unity.id
  sensitive   = true
}


output "uc_access_connector_uami_principal_id" {
  value = azurerm_user_assigned_identity.unity.principal_id
  sensitive   = true
}


output "uc_access_connector_uami_id" {
  value = azurerm_user_assigned_identity.unity.id
  sensitive   = true
}


