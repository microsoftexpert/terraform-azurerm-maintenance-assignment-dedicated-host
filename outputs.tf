# ---------------------------------------------------------------------------------------------------------------------
# Identity
# ---------------------------------------------------------------------------------------------------------------------

output "id" {
  description = "The Azure Resource ID of the Maintenance Assignment. Note it nests under the Dedicated Host, not under the Maintenance Configuration: <dedicated_host_id>/providers/Microsoft.Maintenance/configurationAssignments/<configuration name>."
  value       = azurerm_maintenance_assignment_dedicated_host.this.id
}

output "dedicated_host_id" {
  description = "The Resource ID of the Dedicated Host opted into the maintenance window. This is also the ARM scope the assignment record lives under, and therefore the correct least-privilege scope for a role assignment that needs to manage it."
  value       = azurerm_maintenance_assignment_dedicated_host.this.dedicated_host_id
}

output "maintenance_configuration_id" {
  description = "The Resource ID of the assigned Maintenance Configuration, which owns the schedule and reboot behaviour."
  value       = azurerm_maintenance_assignment_dedicated_host.this.maintenance_configuration_id
}

output "location" {
  description = "The Azure region of the assignment record, normalized to the provider's lower-case, space-free form. The maintenance service does not return this field, so this value is the configured one echoed back rather than a value confirmed by Azure."
  value       = azurerm_maintenance_assignment_dedicated_host.this.location
}

output "assignment_name" {
  description = "The name of the assignment record: the last segment of its Resource ID. This resource type has no `name` argument or attribute — the provider names the assignment after the Maintenance Configuration, so this is always the configuration's name."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.maintenance_configuration_id)[8]
}

output "target_resource_type" {
  description = "The ARM resource type this module assigns a maintenance configuration to. Useful as a discriminator when several assignment modules feed one inventory or report."
  value       = "Microsoft.Compute/hostGroups/hosts"
}

# ---------------------------------------------------------------------------------------------------------------------
# Parsed identity — the segments of the two input Resource IDs, so consumers do not have to re-parse them
# ---------------------------------------------------------------------------------------------------------------------

output "subscription_id" {
  description = "The subscription GUID the Dedicated Host, and therefore the assignment record, lives in."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.dedicated_host_id)[2]
}

output "dedicated_host_name" {
  description = "The name of the Dedicated Host opted into the maintenance window."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.dedicated_host_id)[10]
}

output "host_group_name" {
  description = "The name of the Dedicated Host Group the host belongs to. A Dedicated Host ID is two levels deep, so the group name is a distinct segment and is not recoverable from the host name alone."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.dedicated_host_id)[8]
}

output "dedicated_host_resource_group_name" {
  description = "The resource group of the Dedicated Host Group. The assignment record is created under the host, so this is the resource group the assignment is governed within."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.dedicated_host_id)[4]
}

output "maintenance_configuration_name" {
  description = "The name of the assigned Maintenance Configuration. This doubles as the assignment's own name."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.maintenance_configuration_id)[8]
}

output "maintenance_configuration_resource_group_name" {
  description = "The resource group of the assigned Maintenance Configuration. This segment is NOT recoverable from the assignment's Resource ID, which carries only the configuration's name — emit it here or it is lost to any consumer holding the assignment alone."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.maintenance_configuration_id)[4]
}

output "maintenance_configuration_subscription_id" {
  description = "The subscription GUID of the assigned Maintenance Configuration."
  value       = split("/", azurerm_maintenance_assignment_dedicated_host.this.maintenance_configuration_id)[2]
}

# ---------------------------------------------------------------------------------------------------------------------
# Derived posture — facts about this assignment that are consequential, invisible in the plan, and not inferable
# from any single field
# ---------------------------------------------------------------------------------------------------------------------

output "is_cross_subscription_assignment" {
  description = "True when the Maintenance Configuration lives in a different subscription from the Dedicated Host. Cross-subscription assignments require the caller's identity to hold read access on the configuration's subscription as well as write access on the host, which is a common cause of an apply that succeeds in one environment and fails in another."
  value       = lower(split("/", azurerm_maintenance_assignment_dedicated_host.this.maintenance_configuration_id)[2]) != lower(split("/", azurerm_maintenance_assignment_dedicated_host.this.dedicated_host_id)[2])
}

output "is_cross_resource_group_assignment" {
  description = "True when the Maintenance Configuration lives in a different resource group from the Dedicated Host. Not a problem in itself, but it means deleting the configuration's resource group silently removes the schedule while this assignment record remains in state."
  value       = lower(split("/", azurerm_maintenance_assignment_dedicated_host.this.maintenance_configuration_id)[4]) != lower(split("/", azurerm_maintenance_assignment_dedicated_host.this.dedicated_host_id)[4])
}

output "assignment_name_is_the_configuration_name" {
  description = "Constant true. The assignment's name is not a caller choice: the provider sets it to the Maintenance Configuration's name. Renaming the configuration therefore renames this record, and the rename arrives as a replacement rather than an update."
  value       = true
}

output "same_named_configurations_collide_on_this_target" {
  description = "Constant true. The assignment's Resource ID identifies the configuration by NAME only — the configuration's subscription and resource group are absent from it. Two Maintenance Configurations that share a name cannot both be assigned to this host: the second write targets the same record as the first and overwrites it. Give configurations globally distinct names if any host may be opted into more than one."
  value       = true
}

output "overlapping_windows_trigger_only_one_configuration" {
  description = "Constant true. Azure documents that when a resource carries two Maintenance Configurations with the same trigger time and the same patch-installation settings, only one of them is triggered — with no error on either. Stagger start times across configurations assigned to the same host; a second window that never fires looks identical in Terraform to one that does."
  value       = true
}

output "location_is_never_returned_by_the_api" {
  description = "Constant true. The maintenance service does not return the assignment's location, so the provider falls back to the configured value on every read. A wrong region can never be detected as drift and will never self-correct; it shows up as an apply failure or as a schedule that quietly never runs."
  value       = true
}

output "every_argument_forces_replacement" {
  description = "Constant true. The resource has no update operation at all: all three arguments are force-new. Any change to the host, the configuration, or the region destroys the assignment and creates a new one, which briefly leaves the host outside every maintenance window."
  value       = true
}

output "configuration_id_casing_is_diff_suppressed" {
  description = "Constant true. The provider suppresses case-only differences on maintenance_configuration_id, so when the ID recorded in state differs from the configured one purely in casing — the usual result of an import or of an API round-trip that re-cases the value — no replacement is planned. Every other kind of difference on this field still forces one."
  value       = true
}

output "dedicated_host_id_casing_forces_replacement" {
  description = "Constant true. Unlike maintenance_configuration_id, the dedicated_host_id field carries no case-difference suppression on this resource type, so a case-only difference between the ID in state and the ID in configuration is planned as a replacement rather than ignored. The scale set assignment module suppresses it, which is why the two are not interchangeable in a refactor."
  value       = true
}

output "create_is_retried_while_the_target_is_pending" {
  description = "Constant true. A target that has only just become available is not yet assignable, and Azure says so with a specific error. The provider retries that error rather than failing, so an assignment created in the same apply as its host normally succeeds without an explicit dependency or wait."
  value       = true
}

output "create_timeout_is_the_retry_budget" {
  description = "Constant true. The retry above runs for the whole create timeout, not for a separate fixed window. Lowering timeouts.create below the target's readiness delay converts a recoverable pending state into a hard apply failure, so shorten it only with that trade-off in mind."
  value       = true
}

output "destroy_silently_ends_maintenance_coverage" {
  description = "Constant true. Destroying this module removes only the opt-in: the Dedicated Host and the Maintenance Configuration both survive, and the host reverts to the platform's own update schedule with no deferral. Nothing errors and nothing alerts. Treat a removed assignment as a change to the maintenance posture of the host, not as the cleanup of an inert record."
  value       = true
}

output "assignment_orphans_if_the_host_is_deleted_first" {
  description = "Constant true, and specific to Dedicated Hosts. Azure documents that configuration assignments attached to a host are NOT cleaned up when the host is deleted; the record survives the resource it pointed at. Terraform destroys the assignment before the host when both are managed together, but a host deleted out of band leaves an orphan that has to be removed by hand."
  value       = true
}

output "host_recreation_requires_reassignment" {
  description = "Constant true, and the trap most likely to go unnoticed. If a Dedicated Host is re-created with the same name, Maintenance Configurations keeps the OLD host's internal identifier, so the window stops blocking platform updates on the new host. Because the Resource ID string is unchanged, Terraform sees no drift and plans nothing. Azure repairs this automatically within twelve hours; to fix it sooner, taint or replace this assignment so it is removed and re-created."
  value       = true
}

output "rbac_derives_from_the_target_scope" {
  description = "Constant true. The assignment record lives under the Dedicated Host's ARM scope, so write access on the host is sufficient to create or delete it — no permission on the Maintenance Configuration is checked at that point. Anyone who can manage the host can take it out of its maintenance window."
  value       = true
}

output "only_the_host_scope_applies_here" {
  description = "Constant true. Of the maintenance scopes Azure publishes, only Host supports dedicated hosts; guest patching and OS image upgrades do not apply to host infrastructure. The assignment carries the configuration's ID and nothing else, so neither Terraform nor the provider can see the configuration's scope, and a mismatch is rejected by the service at apply, never at plan."
  value       = true
}

output "an_existing_assignment_blocks_create" {
  description = "Constant true. If this configuration is already assigned to this host — created in the portal, by a script, or by another state file — the provider refuses to adopt it and fails the apply with a resource-already-exists error. Import the existing assignment instead. The provider-level feature that would overwrite it is a caller-side setting and is deliberately not exposed by this module."
  value       = true
}
