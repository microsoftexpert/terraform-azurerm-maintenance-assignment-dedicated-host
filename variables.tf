# ---------------------------------------------------------------------------------------------------------------------
# Primary identity — every field on this resource is force-new
#
# This resource type has no `name` argument. The assignment record is named after the Maintenance Configuration
# it points at, and its Resource ID nests under the Dedicated Host:
#
#   <dedicated_host_id>/providers/Microsoft.Maintenance/configurationAssignments/<configuration name>
#
# Two consequences follow from that, and both are enforced or documented below:
#   * the configuration's resource group is NOT part of the assignment ID, so two configurations that share a
#     name cannot both be assigned to the same host; and
#   * write access to the Dedicated Host is enough to remove it from its maintenance window — no permission on
#     the Maintenance Configuration is involved.
# ---------------------------------------------------------------------------------------------------------------------

variable "dedicated_host_id" {
  description = <<-EOT
    The Resource ID of the Dedicated Host the maintenance configuration is assigned to.

    Expected shape, with exactly these segments and no more:
      /subscriptions/<guid>/resourceGroups/<rg>/providers/Microsoft.Compute/hostGroups/<group>/hosts/<host>

    A Dedicated Host is physical infrastructure, so this assignment governs host-level maintenance — the platform
    updates that would otherwise land on the host's own schedule. It is a different concern from assigning a
    configuration to the guest VMs running on that host, which is
    `terraform-azurerm-maintenance-assignment-virtual-machine`.

    Ordering matters on the way out. Azure documents that configuration assignments attached to a Dedicated Host
    are not cleaned up when the host is deleted, so destroy this assignment before the host rather than deleting
    the host out of band. Terraform's own dependency ordering does this correctly when both are managed here.

    Immutable: changing this forces a new assignment to be created.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.dedicated_host_id)) > 0 && var.dedicated_host_id == trimspace(var.dedicated_host_id)
    error_message = "dedicated_host_id must not be empty and must carry no leading or trailing whitespace (Resource IDs copied from the portal often bring a trailing newline with them)."
  }

  validation {
    condition = can(regex(
      "^/subscriptions/[^/]+/resourcegroups/[^/]+/providers/microsoft[.]compute/hostgroups/[^/]+/hosts/[^/]+$",
      lower(var.dedicated_host_id)
    ))
    error_message = "dedicated_host_id must be a complete Dedicated Host Resource ID of the form /subscriptions/<guid>/resourceGroups/<rg>/providers/Microsoft.Compute/hostGroups/<group>/hosts/<host> — a Host GROUP ID, which stops at the group segment, is not accepted."
  }

  validation {
    condition = can(regex(
      "^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Compute/hostGroups/[^/]+/hosts/[^/]+$",
      var.dedicated_host_id
    ))
    error_message = "dedicated_host_id has the right shape but the wrong casing. The provider parses Resource IDs case-sensitively on the fixed segments, so they must read exactly \"subscriptions\", \"resourceGroups\", \"providers\", \"Microsoft.Compute\", \"hostGroups\", \"hosts\"."
  }

  validation {
    condition = can(regex(
      "^/subscriptions/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/",
      var.dedicated_host_id
    ))
    error_message = "The subscription segment of dedicated_host_id must be a subscription GUID, not a subscription display name. The provider does not check this segment, so a wrong value here fails at apply with a resource-not-found error rather than at plan."
  }

  validation {
    condition = !can(regex(
      "/virtualmachinescalesets/|/providers/microsoft[.]compute/virtualmachines/",
      lower(var.dedicated_host_id)
    ))
    error_message = "dedicated_host_id is a Virtual Machine or Virtual Machine Scale Set ID. Use terraform-azurerm-maintenance-assignment-virtual-machine for a VM, or terraform-azurerm-maintenance-assignment-virtual-machine-scale-set for a scale set."
  }

  validation {
    condition = !can(regex(
      "/providers/microsoft[.]maintenance/",
      lower(var.dedicated_host_id)
    ))
    error_message = "dedicated_host_id is a Microsoft.Maintenance Resource ID — the arguments look reversed. The Maintenance Configuration ID belongs in maintenance_configuration_id, and this variable takes the host being opted in."
  }
}

variable "maintenance_configuration_id" {
  description = <<-EOT
    The Resource ID of the Maintenance Configuration to assign. Wire this from the
    `terraform-azurerm-maintenance-configuration` module's `id` output.

    Expected shape:
      /subscriptions/<guid>/resourceGroups/<rg>/providers/Microsoft.Maintenance/maintenanceConfigurations/<name>

    For a Dedicated Host the configuration must use the `Host` scope — it is the only scope Azure documents as
    supporting dedicated hosts. A configuration built for guest patching or for scale set image upgrades does not
    apply to host infrastructure, and the mismatch is rejected by the service at apply rather than at plan,
    because the assignment record carries only the configuration's ID and never its scope.

    Two `Host`-scope limits are worth knowing before writing the schedule on the configuration module: a host
    maintenance window must be at least two hours long, and updates deferred by the window are applied
    automatically once the 35-day rolling deferral period expires.

    The configuration's NAME becomes the assignment's name, and the configuration's resource group does not appear
    in the assignment's Resource ID at all. Two configurations that share a name therefore collide on the same
    host even when they live in different resource groups or subscriptions.

    Immutable: changing this forces a new assignment to be created.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.maintenance_configuration_id)) > 0 && var.maintenance_configuration_id == trimspace(var.maintenance_configuration_id)
    error_message = "maintenance_configuration_id must not be empty and must carry no leading or trailing whitespace."
  }

  validation {
    condition = can(regex(
      "^/subscriptions/[^/]+/resourcegroups/[^/]+/providers/microsoft[.]maintenance/maintenanceconfigurations/[^/]+$",
      lower(var.maintenance_configuration_id)
    ))
    error_message = "maintenance_configuration_id must be a complete Maintenance Configuration Resource ID of the form /subscriptions/<guid>/resourceGroups/<rg>/providers/Microsoft.Maintenance/maintenanceConfigurations/<name>."
  }

  validation {
    condition = can(regex(
      "^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Maintenance/maintenanceConfigurations/[^/]+$",
      var.maintenance_configuration_id
    ))
    error_message = "maintenance_configuration_id has the right shape but the wrong casing. The fixed segments must read exactly \"subscriptions\", \"resourceGroups\", \"providers\", \"Microsoft.Maintenance\", \"maintenanceConfigurations\"."
  }

  validation {
    condition = can(regex(
      "^/subscriptions/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/",
      var.maintenance_configuration_id
    ))
    error_message = "The subscription segment of maintenance_configuration_id must be a subscription GUID, not a subscription display name."
  }

  validation {
    condition = !can(regex(
      "/configurationassignments/",
      lower(var.maintenance_configuration_id)
    ))
    error_message = "maintenance_configuration_id is a configuration ASSIGNMENT ID, not a configuration ID — this looks like another assignment module's `id` output. Wire the terraform-azurerm-maintenance-configuration module's `id` output instead."
  }

  validation {
    condition = !can(regex(
      "/providers/microsoft[.]compute/",
      lower(var.maintenance_configuration_id)
    ))
    error_message = "maintenance_configuration_id is a Microsoft.Compute Resource ID — the arguments look reversed. The Dedicated Host belongs in dedicated_host_id."
  }
}

variable "location" {
  description = <<-EOT
    The Azure region of the assignment record, e.g. "eastus", "eastus2", "westus2", "centralus". This must be the
    region of the Dedicated Host named in `dedicated_host_id`.

    The provider normalizes this value (lower-cased, spaces removed), so "East US" and "eastus" are the same
    input. Its region check is best-effort: the list of legal regions is fetched from the Azure metadata service
    at provider configuration time, and when that list is unavailable — which includes every offline
    `terraform validate` — the check degrades to "must not be empty". The structural checks below run regardless.

    The maintenance service does not return this field, so its value in state is only ever the value supplied
    here. A wrong region is never corrected by a refresh and never shows as drift; it surfaces as an apply-time
    failure or as a window that silently never fires.

    Immutable: changing this forces a new assignment to be created.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.location)) > 0 && var.location == trimspace(var.location)
    error_message = "location must not be empty and must carry no leading or trailing whitespace."
  }

  validation {
    condition     = !strcontains(var.location, "/")
    error_message = "location is an Azure region name such as \"eastus\", not a Resource ID or a path."
  }

  validation {
    condition     = can(regex("^[a-z0-9]+$", lower(replace(var.location, " ", ""))))
    error_message = "location must normalize to an Azure region name made up only of letters and digits, e.g. \"eastus\", \"East US\", \"westus2\". Hyphenated or underscored forms such as \"us-east-1\" or \"east_us\" are not Azure region names."
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Universal tail — this resource type supports neither tags nor an update operation, so only the three
# supported timeouts are carried
# ---------------------------------------------------------------------------------------------------------------------

variable "timeouts" {
  description = <<-EOT
    Optional operation timeouts (Go duration strings, e.g. "30m"). Every field on this resource is force-new, so
    the provider exposes no update timeout.
      create = defaults to 30m
      read   = defaults to 5m
      delete = defaults to 30m

    An `update` key supplied here is DISCARDED SILENTLY. Terraform's object-type conversion drops attributes the
    type does not declare, with no error and no warning, so a caller who expects an update timeout to take effect
    gets no signal that it did not.

    The create timeout is also the retry budget. Azure rejects an assignment against a target that has only just
    become available with "It may take a few minutes after starting a VM for it to become available to assign to
    a configuration", and the provider retries that specific error for the whole create timeout. Lowering the
    create timeout below the target's readiness delay converts a recoverable condition into a hard failure.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition = var.timeouts == null ? true : alltrue([
      for v in [var.timeouts.create, var.timeouts.read, var.timeouts.delete] :
      v == null ? true : length(trimspace(v)) > 0
    ])
    error_message = "Each supplied timeouts value must be a non-empty duration string. Omit the key entirely to take the provider default."
  }

  validation {
    condition = var.timeouts == null ? true : alltrue([
      for v in [var.timeouts.create, var.timeouts.read, var.timeouts.delete] :
      v == null ? true : !can(regex("^[0-9]+([.][0-9]+)?$", trimspace(v)))
    ])
    error_message = "Each timeouts value must carry a unit, e.g. \"30m\", \"1h30m\", \"90s\". A bare number such as \"30\" has no unit and is rejected when the duration is parsed."
  }
}
