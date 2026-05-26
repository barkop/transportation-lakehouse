
##############################################################################################
#######     AZURE DATABRICKS WORKSPACE CREATION
##############################################################################################

resource "azurerm_databricks_workspace" "dbw" {
  resource_group_name               = var.rg_name
  location                          = var.region
  name                              = "dbw-${var.workload}-${var.environment}-${var.region_short}-${var.team}"
  managed_resource_group_name       =  "rg-${var.workload}-${var.environment}-${var.region_short}-${var.team}-managed"
  sku                               = "premium"
  custom_parameters {
    no_public_ip                    = false      # if true than clusters cannot talk to the internet (e.g. pip install package will not work) 
    storage_account_name            = "st${var.workload}${var.environment}${var.region_short}${var.team}mng"                                                  
  }
  
  timeouts {
    create = "60m"
    update = "60m"
    delete = "60m"
  }
}




