
# Outputs
output "key_vault_id" {
  description = "ID Key Vault"
  value       = azurerm_key_vault.kv.id
}

output "key_vault_uri" {
  description = "URI Key Vault"
  value       = azurerm_key_vault.kv.vault_uri
}

output "key_vault_name" {
  description = "Nazwa Key Vault"
  value       = azurerm_key_vault.kv.name
}
