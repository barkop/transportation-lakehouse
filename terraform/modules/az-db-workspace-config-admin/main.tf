
####################################################################################
#######     WORKSPACE  ASSIGNMENT
####################################################################################

resource "databricks_metastore_assignment" "dbw_to_uc" {
  provider = databricks.account

  metastore_id         = var.uc_metastore_id
  workspace_id         = var.dbw_id
}



####################################################################################
#######     USER GROUPS DEFINITION
####################################################################################

resource "databricks_group" "workspace_access" {
  provider = databricks.account
  display_name = "gr-dbw-access-${var.dbw_name}"
}


resource "databricks_group" "adls_credential_owners" {
  provider = databricks.account
  display_name = "gr-adls-credential-${var.environment}-owners"
}


resource "databricks_group" "adls_location_owners" {
  provider = databricks.account
  display_name = "gr-adls-location-${var.environment}-owners"
}


resource "databricks_group" "catalog_owners" {
  provider = databricks.account
  display_name = "gr-catalog-${var.layers_config.team_name}-${var.environment}-owners"
}


resource "databricks_group" "catalog_users" {
  provider = databricks.account
  display_name = "gr-catalog-${var.layers_config.team_name}-${var.environment}-users"
}



####################################################################################
#######     ADDING MYSELF TO EACH GROUP
####################################################################################

data "azurerm_client_config" "current" {}


data "azuread_user" "current" {
  object_id = data.azurerm_client_config.current.object_id
}


data "databricks_user" "me" {
  provider  = databricks.account
  user_name = data.azuread_user.current.user_principal_name
}

resource "databricks_group_member" "me_to_workspace_access" {
  provider = databricks.account
  group_id  = databricks_group.workspace_access.id
  member_id = data.databricks_user.me.id
}

resource "databricks_group_member" "me_to_adls_credential_owners" {
  provider = databricks.account
  group_id  = databricks_group.adls_credential_owners.id
  member_id = data.databricks_user.me.id
}


resource "databricks_group_member" "me_to_adls_location_owners" {
  provider = databricks.account
  group_id  = databricks_group.adls_location_owners.id
  member_id = data.databricks_user.me.id
}


resource "databricks_group_member" "me_to_catalog_owners" {
  provider = databricks.account
  group_id  = databricks_group.catalog_owners.id
  member_id = data.databricks_user.me.id
}


resource "databricks_group_member" "me_to_catalog_users" {
  provider = databricks.account
  group_id  = databricks_group.catalog_users.id
  member_id = data.databricks_user.me.id
}


####################################################################################
#######     ADDING USERS TO THE "CATALOG USERS" and "me_to_workspace_access" GROUP
####################################################################################


data "databricks_user" "members" {
  provider  = databricks.account
  for_each  = toset(var.layers_config.access_for)     # User list passed to the module as variable
  user_name = each.key
}


resource "databricks_group_member" "passed_to_catalog_users" {
  provider  = databricks.account
  for_each  = toset(var.layers_config.access_for)
  group_id  = databricks_group.catalog_users.id
  member_id = data.databricks_user.members[each.key].id
}

resource "databricks_group_member" "passed_to_workspace_access" {
  provider  = databricks.account
  for_each  = toset(var.layers_config.access_for)
  group_id  = databricks_group.workspace_access.id
  member_id = data.databricks_user.members[each.key].id
}



resource "time_sleep" "wait_for_user_groups" {        # Waiting for the groups to be ready
  depends_on = [ 
    databricks_group_member.me_to_workspace_access,
    databricks_group_member.me_to_adls_credential_owners,
    databricks_group_member.me_to_adls_location_owners,
    databricks_group_member.me_to_catalog_owners,
    databricks_group_member.me_to_catalog_users,
    databricks_group_member.passed_to_catalog_users,
    databricks_group_member.passed_to_workspace_access
]
  
  create_duration = "120s"
}



####################################################################################
#######     STORAGE CREDENTIALS + EXTERNAL LOCATION FOR ADLS
####################################################################################

resource "databricks_storage_credential" "adls" {
  provider = databricks.workspace
  name    = "sc-adls-${var.environment}"
  comment = "managed from terraform"
  owner   = databricks_group.adls_credential_owners.display_name
  azure_managed_identity {
    access_connector_id = var.uc_access_connector_id
    managed_identity_id = var.uc_access_connector_uami_id
  }

  depends_on = [ time_sleep.wait_for_user_groups ]
}


# Nadaj uprawnienia do tworzenia external locations
resource "databricks_grants" "storage_credential_grants" {
  provider = databricks.workspace
  storage_credential = databricks_storage_credential.adls.id
  
  grant {
    principal  = databricks_group.catalog_users.display_name
    privileges = ["CREATE_EXTERNAL_LOCATION", "READ_FILES", "WRITE_FILES"]
  }

  grant {
    principal  = databricks_group.adls_credential_owners.display_name
    privileges = ["ALL_PRIVILEGES"]
  }

}


resource "time_sleep" "wait_for_storage_credential" {     # without this pause some error may occur on catalog / schema configuration
  depends_on = [ databricks_grants.storage_credential_grants ]
  
  create_duration = "120s"
}


resource "databricks_external_location" "adls_containers" {
  provider  = databricks.workspace
  for_each =  toset(var.all_containers)
  name      = "loc-adls-${each.key}-${var.environment}"
  comment   = "managed from terraform"
  owner     = databricks_group.adls_location_owners.display_name
  url = format("abfss://%s@%s.dfs.core.windows.net/",
    each.key,
    var.adls_name
  )
  credential_name = databricks_storage_credential.adls.id

  depends_on = [ time_sleep.wait_for_storage_credential ]
}

resource "time_sleep" "wait_for_external_location" {     # without this pause some error may occur on catalog / schema configuration
  depends_on = [ databricks_external_location.adls_containers ]
  
  create_duration = "120s"
}

####################################################################################
#######    CATALOG AND SCHEMA CONFIGURATION AND ACCESS
####################################################################################


resource "databricks_catalog" "adls" {
  provider = databricks.workspace
  name    = "${var.layers_config.catalog_name}_${var.layers_config.team_name}_${var.environment}"
  comment = "managed from terraform"
  owner   = databricks_group.catalog_owners.display_name
  metastore_id = var.uc_metastore_id
  storage_root = "${databricks_external_location.adls_containers[var.unity_root_container].url}${var.layers_config.team_name}"

  depends_on = [ time_sleep.wait_for_external_location ]
}


resource "databricks_grants" "catalog_grants" {
  provider = databricks.workspace
  catalog  = databricks_catalog.adls.name 

  grant {
    principal  = databricks_group.catalog_users.display_name
    privileges = ["USE_CATALOG"]
  }

  depends_on = [ databricks_catalog.adls ]
}


resource "time_sleep" "wait_for_catalog_grants" {     # without this pause some error may occur on catalog / schema configuration
  depends_on = [ databricks_grants.catalog_grants ]
  
  create_duration = "120s"
}



resource "databricks_schema" "adls" {
  provider = databricks.workspace
  for_each = var.layers_config.schema_names
  name = "${each.key}${each.value.if_create_subpath ? "_${var.layers_config.team_name}" : ""}"
  owner        = databricks_group.catalog_owners.display_name
  catalog_name = databricks_catalog.adls.name
  comment      = "managed from terraform"
  storage_root = join(
    "/",
    compact([
      trimsuffix(
        databricks_external_location.adls_containers[each.value.container_path].url,
        "/"
      ),
      each.value.if_create_subpath ? var.layers_config.team_name : null
    ])
  )
  depends_on = [ time_sleep.wait_for_catalog_grants ]
}


resource "databricks_grants" "schema_grants" {
  provider = databricks.workspace
  for_each = var.layers_config.schema_names
  schema   = databricks_schema.adls[each.key].id

  grant {
    principal = databricks_group.catalog_users.display_name
    privileges = each.value.if_only_select ? ["USE_SCHEMA", "SELECT"] : ["ALL_PRIVILEGES"] 
  }

  depends_on = [ databricks_schema.adls ]
}



####################################################################################
#######    GRANTING ACCESS TO THE WORKSPACE, FOLDERS AD COMPUTE
####################################################################################


resource "databricks_mws_permission_assignment" "users_group_assignment" {
  provider     = databricks.account
  workspace_id = var.dbw_id
  principal_id = databricks_group.workspace_access.id
  permissions  = ["USER"]
  
  depends_on = [ time_sleep.wait_for_user_groups ]  
}


locals {
  workspace_dirs = {
    "/Repos"            = "CAN_EDIT"
  }
}

resource "databricks_permissions" "shared_folder" {
  provider = databricks.workspace
  for_each = local.workspace_dirs
  directory_path = each.key

  access_control {
    group_name       = databricks_group.workspace_access.display_name
    permission_level = each.value
  }

  depends_on = [ databricks_mws_permission_assignment.users_group_assignment ] 

}


data "databricks_spark_version" "latest_lts" {
  provider          = databricks.workspace
  long_term_support = true
}



resource "databricks_cluster" "single_node_smallest" {
  provider = databricks.workspace
  
  cluster_name  = "smallest-single-${var.layers_config.team_name}-${var.environment}"
  spark_version           = data.databricks_spark_version.latest_lts.id 
  node_type_id  = "Standard_F4"
  
  autotermination_minutes = 10
  
  spark_conf = {
    "spark.databricks.cluster.profile" = "singleNode"
    "spark.master"                      = "local[*]"
  }
  
  depends_on = [ time_sleep.wait_for_user_groups ] 

}


resource "databricks_permissions" "cluster_permissions" {
  provider   = databricks.workspace
  cluster_id = databricks_cluster.single_node_smallest.id

  access_control {
    group_name       = databricks_group.workspace_access.display_name
    permission_level = "CAN_RESTART"              # CAN_RESTART includes CAN_ATTACH_TO privlidges
  }

  depends_on = [ databricks_cluster.single_node_smallest ] 

}


# ####################################################################################
# #######    SQL WAREHOUSE ENDPOINT
# ####################################################################################


# resource "databricks_sql_endpoint" "smallest" {
#   provider = databricks.workspace

#   name               = "smallest-sql-${var.layers_config.team_name}-${var.environment}"
#   cluster_size       = "2X-Small"
#   min_num_clusters   = 1
#   max_num_clusters   = 1
#   auto_stop_mins     = 10
  
#   enable_serverless_compute = false
#   #warehouse_type = "PRO"  # or "CLASSIC"
  
#   no_wait = true

#   depends_on = [ time_sleep.wait_for_user_groups ]   

# }

# resource "databricks_permissions" "warehouse_usage" {
#   provider   = databricks.workspace
#   sql_endpoint_id = databricks_sql_endpoint.smallest.id

#   access_control {
#     group_name       = databricks_group.workspace_access.display_name
#     permission_level = "CAN_USE"            # CAN_RESTART includes CAN_ATTACH_TO privlidges
#   }

#   depends_on = [ databricks_sql_endpoint.smallest ] 

# }

