resource "azurerm_maintenance_assignment_dedicated_host" "this" {
  dedicated_host_id            = var.dedicated_host_id
  maintenance_configuration_id = var.maintenance_configuration_id
  location                     = var.location

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
