
terraform {
  required_version = ">= 1.0"
  
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
#      version = "~> 3.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 2.0"
    }  
    databricks = {
      source  = "databricks/databricks"
      version = ">= 1.48.0" 
      configuration_aliases = [
        databricks.account,
        databricks.workspace
      ]
    }     
  }
}
