
output "external_location_urls" {
  value = {
    for container_name, ext_loc in databricks_external_location.adls_containers : 
      container_name => ext_loc.url
  }
}
