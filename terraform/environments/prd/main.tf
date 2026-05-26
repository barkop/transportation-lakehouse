
###########################################################################################################################
###   
###   GETTING VARIABLES RELATED TO DATABRICKS ACCOUNT AND UNITY CATALOG (CREATED IN SEPARETE PROJECT)
###   
###########################################################################################################################

data "terraform_remote_state" "unity_catalog_we" {
  backend = "azurerm" 
  
  config = {
    resource_group_name  = ""
    storage_account_name = ""
    container_name       = ""
    key                  = ""
  }
}

locals {
  databricks_account_id   = data.terraform_remote_state.unity_catalog_we.outputs.databricks_account_id
  uc_metastore_id         = data.terraform_remote_state.unity_catalog_we.outputs.uc_metastore_id
  uc_access_connector_id  = data.terraform_remote_state.unity_catalog_we.outputs.uc_access_connector_id
  uc_access_connector_uami_id           = data.terraform_remote_state.unity_catalog_we.outputs.uc_access_connector_uami_id  
  uc_access_connector_uami_principal_id = data.terraform_remote_state.unity_catalog_we.outputs.uc_access_connector_uami_principal_id
}


###########################################################################################################################
###   
###   CONFIGURATION FOR DATABRICKS WORKSPACES (MEDALION LAYERS, USER GROUPS ACCESS, CATALOGS, SCHEMAS)
###   
###########################################################################################################################

locals {
  workload              = ""
  environment           = "prd"
  region                = "westeurope"
  region_short          = "we"
  unity_root_container  = "unity-container"
  all_data_containers   = ["metadata", "raw", "bronze", "silver", "gold"]
  
  
  config_dbw_admin = {
    team_name    = "dwh"
    catalog_name = "transport"  
    access_for  = ["engineer@domena.com", "tech@domena.com"] 
    schema_names = {
      # schema name (db) = {container name (adls path), parameter indicating if subpath with team name should be created (eg. gold/dwh), flag for privlidges scope on schema) 
      admin_stuff = { container_path = "metadata" ,if_create_subpath = false ,if_only_select = false }
      raw         = { container_path = "raw"      ,if_create_subpath = false ,if_only_select = false }
      bronze      = { container_path = "bronze"   ,if_create_subpath = false ,if_only_select = false }
      silver      = { container_path = "silver"   ,if_create_subpath = false ,if_only_select = false }
      gold        = { container_path = "gold"     ,if_create_subpath = true  ,if_only_select = false }   
    }
  }
  
  config_dbw_bi = {
    team_name    = "bi"
    catalog_name = "transport"  
    access_for  = ["analyst@domena.com", "tech@domena.com"] 
    schema_names = {
      silver      = { container_path = "silver"   ,if_create_subpath = false ,if_only_select = true  }
      gold        = { container_path = "gold"     ,if_create_subpath = true  ,if_only_select = false }   
    }
  }
}



###########################################################################################################################
###
###   CREATING STORAGE ACCOUNTS FOR MEDALION ARCHITECTURE LAKEHOUSE
###
###########################################################################################################################

module "az_db_storage" {
  source       = "../../modules/az-db-storage-creation"

  providers = {
    azurerm         = azurerm.admin      
    azuread         = azuread
  }

  workload          = local.workload
  environment       = local.environment
  region            = local.region
  region_short      = local.region_short
  all_containers    = concat(local.all_data_containers, [local.unity_root_container])
  uc_access_connector_uami_principal_id = local.uc_access_connector_uami_principal_id
}


###########################################################################################################################
###   --- DWH ---
###   CREATING WORKSPACE AZURE RESOURCES FOR DATA WAREHOUSE TEAM
###
###########################################################################################################################


module "az_db_workspace_creation_admin" {
  source       = "../../modules/az-db-workspace-creation"

  providers = {
    azurerm         = azurerm.admin                      # adjust team name
    azuread         = azuread
  #  databricks.account   = databricks.account    
  } 

  team              = local.config_dbw_admin.team_name     # adjust team name

  workload          = local.workload
  environment       = local.environment
  region            = local.region
  region_short      = local.region_short
  rg_name           = module.az_db_storage.rg_name

  depends_on = [ module.az_db_storage ]
}



module "az_db_workspace_config_admin" {
  source       = "../../modules/az-db-workspace-config-admin"

  providers = {
    azurerm         = azurerm.admin      
    azuread         = azuread
    databricks.account   = databricks.account  
    databricks.workspace = databricks.workspace_admin                     # adjust team name  
  }

  dbw_id                  = module.az_db_workspace_creation_admin.dbw_id  # adjust team name
  dbw_name                = module.az_db_workspace_creation_admin.dbw_name  # adjust team name  
  layers_config           = local.config_dbw_admin                        # adjust team name

  environment             = local.environment
  adls_name               = module.az_db_storage.adls_name
  all_containers              = concat(local.all_data_containers, [local.unity_root_container])
  uc_access_connector_id      = local.uc_access_connector_id 
  uc_access_connector_uami_id = local.uc_access_connector_uami_id
  uc_metastore_id             = local.uc_metastore_id
  unity_root_container        = local.unity_root_container
  depends_on = [ module.az_db_workspace_creation_admin ]  
}




###########################################################################################################################
###   --- BI ---
###   CREATING WORKSPACE AZURE RESOURCE
###
###########################################################################################################################


module "az_db_workspace_creation_bi" {
  source       = "../../modules/az-db-workspace-creation"

  providers = {
    azurerm         = azurerm.bi                                 # adjust team name
    azuread         = azuread
  } 

  team              = local.config_dbw_bi.team_name              # adjust team name

  workload          = local.workload
  environment       = local.environment
  region            = local.region
  region_short      = local.region_short
  rg_name           = module.az_db_storage.rg_name

  depends_on = [ module.az_db_workspace_config_admin ]
}


module "az_db_workspace_config_bi" {
  source       = "../../modules/az-db-workspace-config"

  providers = {
    azurerm         = azurerm.bi                               # adjust team name
    azuread         = azuread
    databricks.account   = databricks.account
    databricks.workspace = databricks.workspace_bi             # adjust team name
  } 
   
  dbw_id                  = module.az_db_workspace_creation_bi.dbw_id  # adjust team name
  dbw_name                = module.az_db_workspace_creation_bi.dbw_name  # adjust team name    
  layers_config           = local.config_dbw_bi                # adjust team name
  
  workload                = local.workload
  environment             = local.environment
  region                  = local.region
  region_short            = local.region_short
  unity_root_container    = local.unity_root_container
  uc_metastore_id         = local.uc_metastore_id
  uc_access_connector_id  = local.uc_access_connector_id 
  uc_access_connector_uami_id = local.uc_access_connector_uami_id
  uc_access_connector_uami_principal_id = local.uc_access_connector_uami_principal_id
  external_location_urls  = module.az_db_workspace_config_admin.external_location_urls

  depends_on = [ module.az_db_workspace_creation_bi ]
}


###########################################################################################################################
###   
###   CREATING AZURE DATA FACORTY
###
###########################################################################################################################



module "az_adf_creation" {
  source       = "../../modules/az-adf-and-keyvault-creation"

  providers = {
    azurerm         = azurerm.admin                                 # adjust team name
    azuread         = azuread
  } 

  workload          = local.workload
  environment       = local.environment
  region            = local.region
  region_short      = local.region_short
  rg_name           = module.az_db_storage.rg_name
  adls_id           = module.az_db_storage.adls_id


  depends_on = [ module.az_db_workspace_config_bi ]
}
