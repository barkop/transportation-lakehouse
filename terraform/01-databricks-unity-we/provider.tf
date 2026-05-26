
terraform {
  required_version = ">= 1.0"
  
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 2.0"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "1.50.0" 
    }    
  }
}

provider "azurerm" {
  features {}
}

provider "azuread" {
                    # Automatycznie użyje az login
}

# Provider dla Account-level (Unity Catalog)
provider "databricks" {
  alias      = "account"
  host       = "https://accounts.azuredatabricks.net"
  account_id = var.databricks_account_id
  
  auth_type  = "azure-cli"  # Używa az login
}

