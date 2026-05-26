
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
#      version = ">= 4.24.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 2.0" # Check for the latest version
    }     
    databricks = {
      source  = "databricks/databricks"
      version = ">= 1.48.0" # weź nowszą stabilną
    }
  }
  required_version = ">= 1.0.0"   
}



provider "azurerm" {

  features {
    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }
  }
  subscription_id = var.dwh_subscription_id
  alias = "admin"
}


provider "azurerm" {

  features {
    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }
  }
  subscription_id = var.bi_subscription_id
  alias = "bi"
}


provider "azuread" {

}


provider "databricks" {
  alias      = "account"
  host       = "https://accounts.azuredatabricks.net"
  account_id = local.databricks_account_id  
  
  auth_type  = "azure-cli"  # Używa az login
}


provider "databricks" {
  alias = "workspace_admin"
  auth_type  = "azure-cli"
  host      = module.az_db_workspace_creation_admin.dbw_url
}


provider "databricks" {
  alias = "workspace_bi"
  auth_type  = "azure-cli"
  host      = module.az_db_workspace_creation_bi.dbw_url
}
