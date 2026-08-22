# SCOPE — terraform-azurerm-maintenance-assignment-dedicated-host

## Design intent
Binds one Maintenance Configuration to one Dedicated Host, bringing that physical host's platform maintenance under
a declared window. The single resource `azurerm_maintenance_assignment_dedicated_host` is named `this`. This is the
one maintenance assignment whose blast radius is a piece of hardware: host maintenance can make a host unavailable
and take every VM on it with it, which is why the fault-domain stagger pattern is documented prominently rather
than left implicit. Ownership is split — the configuration owns *when*, this module owns *which host*.

> ⚠️ Host maintenance is **not** guest patching. Assigning a configuration to a host governs the physical host's
> platform updates; the VM operating systems running on it are enrolled separately via
> `terraform-azurerm-maintenance-assignment-virtual-machine`.

## In scope
- `azurerm_maintenance_assignment_dedicated_host` — a single resource named `this`.

## Out of scope / consumed by id
- The Maintenance Configuration (consumed via `maintenance_configuration_id`; owned by
  `terraform-azurerm-maintenance-configuration`). The window, recurrence, and reboot behaviour all live there, and
  its `scope` must suit host infrastructure.
- The Dedicated Host and its host group — physical-capacity resources with their own quota and region/zone
  constraints, declared by the caller as `azurerm_dedicated_host` / `azurerm_dedicated_host_group`.
- **Guest patching.** VMs running on the host are enrolled separately via
  `terraform-azurerm-maintenance-assignment-virtual-machine`.
- Scale-set assignments — owned by `terraform-azurerm-maintenance-assignment-virtual-machine-scale-set`.
- Query-based enrolment — owned by `terraform-azurerm-maintenance-assignment-dynamic-scope`. Note that dynamic
  scopes match virtual machines and Arc-enabled servers, not hosts, so a host is always assigned explicitly.
- RBAC role assignments — compose `terraform-azurerm-role-assignments` at this module's `dedicated_host_id`, which
  is a sufficiently narrow scope.

## Consumes
| Input | Type | Source module |
|---|---|---|
| `dedicated_host_id` | `string` | an `azurerm_dedicated_host` resource in the caller's configuration |
| `maintenance_configuration_id` | `string` | `terraform-azurerm-maintenance-configuration` output `id` |
| `location` | `string` | the host's region |

## 🔑 Required Azure RBAC Roles / Permissions
- `Microsoft.Maintenance/configurationAssignments/write` (plus `/read`, `/delete`) at the **Dedicated Host's**
  scope — the assignment is a child of the host, so permission is needed there rather than on the configuration.
- `Microsoft.Maintenance/maintenanceConfigurations/read` on the configuration being assigned.
- `Microsoft.Compute/hostGroups/hosts/read` on the target host.
- Both are carried by **Contributor** on the resource group, or a custom role granting those actions. Because the
  assignment nests under the host, host scope is sufficient and a resource-group-wide grant is broader than needed.
- No data-plane or key permissions are required — the assignment carries no secret.

## Azure Prerequisites
- An existing Dedicated Host Group and Dedicated Host.
- An existing Maintenance Configuration whose scope suits host infrastructure.
- The `Microsoft.Maintenance` resource provider registered on the target subscription.
- Enough spare capacity in the host group to tolerate a host being unavailable during maintenance, if the workload
  cannot absorb it.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription; the module declares
  none of these.

## Emits
| Output | Description | Kind |
|---|---|---|
| `id` | The Azure Resource ID of the Maintenance Assignment | Passthrough |
| `dedicated_host_id` | The Resource ID of the Dedicated Host opted into the maintenance window | Passthrough |
| `maintenance_configuration_id` | The Resource ID of the assigned Maintenance Configuration, which owns the schedule and reboot behaviour | Passthrough |
| `location` | The Azure region of the assignment record, normalized to the provider's lower-case, space-free form | Passthrough |
| `assignment_name` | The name of the assignment record: the last segment of its Resource ID | Derived |
| `target_resource_type` | The ARM resource type this module assigns a maintenance configuration to | Derived |
| `subscription_id` | The subscription GUID the Dedicated Host, and therefore the assignment record, lives in | Derived |
| `dedicated_host_name` | The name of the Dedicated Host opted into the maintenance window | Derived |
| `host_group_name` | The name of the Dedicated Host Group the host belongs to | Derived |
| `dedicated_host_resource_group_name` | The resource group of the Dedicated Host Group | Derived |
| `maintenance_configuration_name` | The name of the assigned Maintenance Configuration | Derived |
| `maintenance_configuration_resource_group_name` | The resource group of the assigned Maintenance Configuration | Derived |
| `maintenance_configuration_subscription_id` | The subscription GUID of the assigned Maintenance Configuration | Derived |
| `is_cross_subscription_assignment` | True when the Maintenance Configuration lives in a different subscription from the Dedicated Host | Derived |
| `is_cross_resource_group_assignment` | True when the Maintenance Configuration lives in a different resource group from the Dedicated Host | Derived |
| `assignment_name_is_the_configuration_name` | Constant true | Constant |
| `same_named_configurations_collide_on_this_target` | Constant true | Constant |
| `overlapping_windows_trigger_only_one_configuration` | Constant true | Constant |
| `location_is_never_returned_by_the_api` | Constant true | Constant |
| `every_argument_forces_replacement` | Constant true | Constant |
| `configuration_id_casing_is_diff_suppressed` | Constant true | Constant |
| `dedicated_host_id_casing_forces_replacement` | Constant true | Constant |
| `create_is_retried_while_the_target_is_pending` | Constant true | Constant |
| `create_timeout_is_the_retry_budget` | Constant true | Constant |
| `destroy_silently_ends_maintenance_coverage` | Constant true | Constant |
| `assignment_orphans_if_the_host_is_deleted_first` | Constant true, and specific to Dedicated Hosts | Constant |
| `host_recreation_requires_reassignment` | Constant true, and the trap most likely to go unnoticed | Constant |
| `rbac_derives_from_the_target_scope` | Constant true | Constant |
| `only_the_host_scope_applies_here` | Constant true | Constant |
| `an_existing_assignment_blocks_create` | Constant true | Constant |

> No plaintext secret is emitted; any unavoidable secret output is marked `sensitive = true`.

## Provider gotchas
- **Every field is force-new.** `dedicated_host_id`, `maintenance_configuration_id`, and `location` all replace the
  assignment; there is no in-place update path.
- Because nothing is updatable, the provider exposes **no `update` timeout**. The `timeouts` object carries
  `create`, `read`, and `delete` only — passing `update` fails validation.
- Replacement is destroy-then-create, so the host briefly belongs to no managed window. Apply such a change outside
  an active maintenance window.
- **`dedicated_host_id` must reach the host itself**, not the host group: `…/hostGroups/<group>/hosts/<host>`.
  Passing a group ID is rejected. There is no group-level assignment resource, so a whole group means one instance
  per host.
- The resource ID nests under the host, which is also why host scope is a valid RBAC target.
- This resource type has **no `name` input** — the service derives the assignment name — and no `tags` support.
- The configuration's `scope` must suit host infrastructure. A configuration built for in-guest patching does not
  apply, and the mismatch surfaces at apply rather than at plan.
- Removing the assignment returns the host to default platform maintenance behaviour; it does not stop maintenance.
- The provider will not initialize without a caller-side `features {}` block; that belongs to the root module, not
  here.

## Design decisions
- Per this module suite's single-primary-resource convention, the resource is named `this`.
- Per this suite's secure-by-default convention, membership is explicit and singular: one named host per module
  instance. Host maintenance can take a physical host — and therefore every guest on it — offline, so the set of
  participating hosts is treated as security-relevant configuration that should read as a diff.
- Because the provider offers no group-level assignment and no capacity guardrail, the **fault-domain stagger** is
  documented as the recommended pattern (two configurations, hosts split by `platform_fault_domain`) rather than
  hidden in prose. It is the only thing standing between a monthly window and a host group losing all capacity at
  once, and no module-level default can supply it.
- The host-versus-guest distinction is called out in the tagline, Overview, Schema notes, Architecture Notes, Design
  Principles, and Troubleshooting, because a configuration that looks correct but patches nothing inside the guests
  is the most likely way to get this resource wrong.
- Schedule and reboot behaviour are deliberately left to the configuration module, keeping one owner per question.
- The `timeouts` object omits `update` because the resource exposes no update operation — a deliberate shape
  difference from modules whose resources are updatable.
- This resource type supports no tags, so the universal tail is `timeouts` only.
- These are this module suite's conventions; all argument facts are confirmed against the live provider schema.
