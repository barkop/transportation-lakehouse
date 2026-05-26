
####################################################################################################
#######     IMPORTING USERS FROM AZURE ENTRA ID  -  ACCOUNT ADMIN MAY ALREADY EXIST IN DB ACCOUNT
####################################################################################################

data "azurerm_client_config" "current" {}


data "azuread_user" "current" {
  object_id = data.azurerm_client_config.current.object_id
}


data "azuread_users" "all" {
  return_all = true
}


locals {                  
  users_to_sync = {
    for user in data.azuread_users.all.users : user.object_id => user
    if user.user_principal_name != data.azuread_user.current.user_principal_name    # to avoid "already exists" error
  }
}

resource "databricks_user" "account_users" {
  provider     = databricks.account
  for_each     = local.users_to_sync
  user_name    = each.value.user_principal_name
  display_name = each.value.display_name
  active       = each.value.account_enabled
}



####################################################################################################
#######     RESOURCE GROUP AND STORAGE FOR FOR UNITY CATALOG
####################################################################################################


resource "azurerm_resource_group" "unity" {
  name     = "rg-unity-catalog-${var.region_short}"
  location = var.region
}


# Storage Account for Unity Catalog Metastore - Unity Catalog stores there:
# - Metadata about catalogs, schemas, tables
# - Data structure definitions
# - Permissions (who has access to what)
# - Lineage (data transformation history)
resource "azurerm_storage_account" "unity" {
  name                     = "stunitycatalog${var.region_short}"
  resource_group_name      = azurerm_resource_group.unity.name
  location                 = azurerm_resource_group.unity.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = true  # Data Lake Gen2
}

resource "azurerm_storage_container" "unity" {
  name                  = "unity-catalog-${var.region_short}"
  storage_account_name  = azurerm_storage_account.unity.name
  container_access_type = "private"
}


####################################################################################################
#######     DATABRICKS ACCESS CONNECTOR +
#######     USER ASSIGNED IDENTITY USED FOR MANAGING ACCESS BETWEEN CONNECTOR AND STORAGE ACCOUNT
####################################################################################################

resource "azurerm_user_assigned_identity" "unity" {
  name                = "uami-unity-catalog-${var.region_short}"
  resource_group_name = azurerm_resource_group.unity.name
  location            = azurerm_resource_group.unity.location
}


resource "azurerm_role_assignment" "uami_to_st" {
  scope                = azurerm_storage_account.unity.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.unity.principal_id
}


resource "azurerm_databricks_access_connector" "unity" {
  name                = "dbac-unity-catalog-${var.region_short}"
  resource_group_name = azurerm_resource_group.unity.name
  location            = azurerm_resource_group.unity.location
  
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.unity.id]
  }
}


####################################################################################
#######     USER GROUPS DEFINITION (ADDING MYSELF TO THE GROUP)
####################################################################################

data "databricks_user" "me" {
  provider  = databricks.account
  user_name = data.azuread_user.current.user_principal_name
}


resource "databricks_group" "unity_owners" {
  provider = databricks.account
  display_name = "gr-unity-catalog-${var.region_short}-owners"
}


resource "databricks_group_member" "me_to_unity_owners" {
  provider = databricks.account
  group_id  = databricks_group.unity_owners.id
  member_id = data.databricks_user.me.id
}

resource "time_sleep" "wait_for_access_config" {
  depends_on = [ 
    databricks_group_member.me_to_unity_owners,
    azurerm_databricks_access_connector.unity,
    azurerm_role_assignment.uami_to_st 
    ]
  
  create_duration = "120s"
}


####################################################################################
#######     CREATING UNITY CATALOG + DATA ACCESS CONFIGURATION 
####################################################################################

resource "databricks_metastore" "unity" {
  provider = databricks.account
  
  name          = "unity-catalog-${var.region_short}"
  storage_root  = "abfss://${azurerm_storage_container.unity.name}@${azurerm_storage_account.unity.name}.dfs.core.windows.net/"
  force_destroy = false
  region        = azurerm_resource_group.unity.location
  owner         = databricks_group.unity_owners.display_name 
  
  depends_on = [ time_sleep.wait_for_access_config ]
}


resource "databricks_metastore_data_access" "unity" {
  provider = databricks.account
  
  metastore_id = databricks_metastore.unity.id
  name         = "access-unity-catalog-${var.region_short}"
  azure_managed_identity {
    access_connector_id = azurerm_databricks_access_connector.unity.id
    managed_identity_id = azurerm_user_assigned_identity.unity.id
  }
  # is_default = true         # Makes this data access connector assigned by default as storage credential when creating External Locations
  depends_on = [ databricks_metastore.unity ]
}
