
output "rg_name" {
  value = azurerm_resource_group.bricks.name
}

output "adls_name" {
  value = azurerm_storage_account.adls.name
}

output "adls_id" {
  value = azurerm_storage_account.adls.id
}

