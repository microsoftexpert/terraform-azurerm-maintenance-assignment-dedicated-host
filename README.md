# ☁️ Azure **Maintenance Assignment (Dedicated Host)** Terraform Module

> Opts one Dedicated Host into a Maintenance Configuration's schedule, built for `hashicorp/azurerm ~> 4.0`. This governs the physical host's platform maintenance — a different concern from patching the guests running on it.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D%201.12.0-7B42BC?logo=terraform)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host)
[![Resources](https://img.shields.io/badge/1%20resource%20%C2%B7%201%20block-2E7D32)](https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host)

---

## 🧩 Overview

This module manages a single **Azure Maintenance Assignment for a Dedicated Host** (`azurerm_maintenance_assignment_dedicated_host`):

- 🖥️ Binds **one Maintenance Configuration to one Dedicated Host**, bringing that physical host's platform updates under a schedule you control.
- 🧱 Governs **host infrastructure**, not guests. The VMs running on the host are a separate concern, assigned individually with `terraform-azurerm-maintenance-assignment-virtual-machine`.
- 🗓️ Owns **membership only**. The window, recurrence, and reboot behaviour all live on the configuration.
- 🧊 Is **fully immutable**: all three fields force replacement, and the provider exposes no update operation.

> 💡 **Why it matters:** A Dedicated Host is the reason you took the isolation in the first place — and platform maintenance on it can affect every VM it hosts at once. Bringing that under a declared window is the point of this resource, and it is the one maintenance assignment where the blast radius is a piece of physical hardware rather than a single machine.

## ❤️ Support this project

If this module saves you time, consider supporting the work:

- ⭐ **Star** the repository on GitHub
- 🤝 **Connect** on LinkedIn: [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee**: [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
  MC["terraform-azurerm-maintenance-configuration"]
  DHG["Dedicated host group and host (Microsoft.Compute)"]
  VMA["terraform-azurerm-maintenance-assignment-virtual-machine"]
  ASSIGN["terraform-azurerm-maintenance-assignment-dedicated-host"]
  TARGET["Dedicated Host opted into the maintenance window"]
  MC -->|"id feeds maintenance_configuration_id"| ASSIGN
  DHG -->|"host id feeds dedicated_host_id"| ASSIGN
  ASSIGN -->|"governs host-level platform maintenance"| TARGET
  TARGET -->|"guests on the host are a separate assignment"| VMA
  classDef self fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001d33,color:#fff;
  classDef neutral fill:#eef2f6,stroke:#b9c4d0,color:#1b2733;
  class ASSIGN self;
  class TARGET keystone;
  class MC,DHG,VMA neutral;
```

The configuration is upstream. Note the edge to the single-VM sibling: assigning a configuration to a host does **not** cover the guests on that host, which are enrolled separately.

## 🧬 What this module builds

```mermaid
flowchart TB
  subgraph IN["Inputs"]
    D["dedicated_host_id (force-new)"]
    M["maintenance_configuration_id (force-new)"]
    L["location (force-new)"]
  end
  THIS["azurerm_maintenance_assignment_dedicated_host.this"]
  subgraph BLK["Nested blocks"]
    B1["timeouts (create / read / delete only)"]
  end
  subgraph OUT["Outputs"]
    O1["id (nests under the host)"]
    O2["dedicated_host_id"]
    O3["maintenance_configuration_id / location"]
  end
  D --> THIS
  M --> THIS
  L --> THIS
  THIS --> B1
  THIS -->|"emits"| O1
  THIS --> O2
  THIS --> O3
  classDef self fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001d33,color:#fff;
  classDef neutral fill:#eef2f6,stroke:#b9c4d0,color:#1b2733;
  class THIS keystone;
  class D,M,L,B1,O1,O2,O3 neutral;
```

**Resource inventory**

| Resource | Count | Role |
|---|---|---|
| `azurerm_maintenance_assignment_dedicated_host.this` | 1 | The keystone assignment record binding one configuration to one Dedicated Host. |

Nested blocks rendered from typed inputs: `timeouts` (single, with `create` / `read` / `delete` only — this resource has no update operation).

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| azurerm provider | `~> 4.0` |
| Provider block | **None** — the caller configures `provider "azurerm" { features {} }`, auth, and the subscription |
| API provider | `Microsoft.Maintenance` |

**Schema notes that bite** (verified against the live provider schema):

- 🔁 **Every field is force-new.** `dedicated_host_id`, `maintenance_configuration_id`, and `location` all replace the assignment. There is no in-place update path.
- ⏱️ Because nothing is updatable, the provider exposes **no `update` timeout**. This module's `timeouts` object carries `create`, `read`, and `delete` only. Passing `update` is **not** an error -- Terraform's object-type conversion silently discards the undeclared key, so the value is dropped with no diagnostic at all.
- 🆔 The resource ID nests under the **Dedicated Host**: `…/hostGroups/<group>/hosts/<host>/providers/Microsoft.Maintenance/configurationAssignments/<name>`. That is why permission is needed at the host's scope.
- 🧱 **`dedicated_host_id` is the host, not the host group.** The ID must reach all the way to `…/hosts/<host>`; passing a host-group ID is rejected.
- ⚙️ The configuration must use a **host-appropriate scope**. A configuration built for in-guest patching does not apply to host infrastructure, and the mismatch surfaces at apply rather than at plan.
- 🚫 This resource type has **no `name` input** — the service derives the assignment name. There is no `tags` support either; neither is a module variable.
- 🖥️ Assigning a configuration to a host does **not** enrol the VMs on it. Guests need their own assignments.

## 🔑 Required Azure RBAC Roles / Permissions

- `Microsoft.Maintenance/configurationAssignments/write` (plus `/read`, `/delete`) at the **Dedicated Host's** scope — the assignment is a child of the host, so permission is needed there rather than on the configuration.
- `Microsoft.Maintenance/maintenanceConfigurations/read` on the configuration being assigned.
- `Microsoft.Compute/hostGroups/hosts/read` on the target host.
- Both are carried by the built-in **Contributor** on the resource group, or by a custom role granting those actions.
- No data-plane or key permissions are needed; the assignment carries no secrets.

## Azure Prerequisites

- An existing **Dedicated Host Group** and **Dedicated Host** — these are physical-capacity resources with their own quota and region/zone constraints.
- An existing **Maintenance Configuration** whose scope suits host infrastructure — create it with `terraform-azurerm-maintenance-configuration`.
- The `Microsoft.Maintenance` resource provider registered on the target subscription.
- Enough spare capacity in the host group to tolerate host maintenance, if the workload cannot absorb a host being unavailable.
- The caller configures `provider "azurerm" { features {} }`, auth, and the subscription; the module declares none of these.

## 📁 Module Structure

```text
terraform-azurerm-maintenance-assignment-dedicated-host/
├── providers.tf   # required_version >= 1.12.0; azurerm ~> 4.0; no provider block
├── variables.tf   # dedicated_host_id, maintenance_configuration_id, location; timeouts tail (no update)
├── main.tf        # keystone azurerm_maintenance_assignment_dedicated_host.this; dynamic timeouts
├── outputs.tf     # id first, then dedicated_host_id / maintenance_configuration_id / location
├── README.md      # this document
├── SCOPE.md       # the cross-module contract
├── LICENSE        # MIT, Copyright (c) 2026 Casey Wood
└── .gitignore     # canonical library ignore set
```

## ⚙️ Quick Start

```hcl
provider "azurerm" {
  features {}
  # auth + subscription configured here (az login, OIDC, managed identity, or a service principal)
}

module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = "eastus"
}
```

> ℹ️ The caller owns the provider: `features {}`, authentication, and which subscription the provider points at are all root-module concerns. The module never declares them.

> 🧱 `dedicated_host_id` must reach the host itself, not just the host group.

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Typical source |
|---|---|---|
| `dedicated_host_id` | `string` | an `azurerm_dedicated_host` resource in the caller's configuration |
| `maintenance_configuration_id` | `string` | `terraform-azurerm-maintenance-configuration` (`id`) |
| `location` | `string` | the host's region |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Maintenance Assignment Resource ID (first) | references / audit |
| `dedicated_host_id` | The host opted into the window | audit, `terraform-azurerm-role-assignments` scope |
| `maintenance_configuration_id` | The assigned configuration | audit |
| `location` | Region of the assignment record | composition wiring |

## 📚 Example Library

The examples below reference existing resources by ID or name rather than creating them; this module owns only
its own resource. Those references are declared inputs:

```hcl
variable "mc_early_id" {
  description = "id of an existing mc early that these examples reference but do not create."
  type        = string
}

variable "mc_guest_id" {
  description = "id of an existing mc guest that these examples reference but do not create."
  type        = string
}

variable "mc_host_id" {
  description = "id of an existing mc host that these examples reference but do not create."
  type        = string
}

variable "mc_late_id" {
  description = "id of an existing mc late that these examples reference but do not create."
  type        = string
}

variable "mc_new_window_id" {
  description = "id of an existing mc new window that these examples reference but do not create."
  type        = string
}

variable "mc_old_window_id" {
  description = "id of an existing mc old window that these examples reference but do not create."
  type        = string
}

variable "vm_app01_id" {
  description = "id of an existing vm app01 that these examples reference but do not create."
  type        = string
}

variable "vm_app02_id" {
  description = "id of an existing vm app02 that these examples reference but do not create."
  type        = string
}
```

<details><summary><strong>1 · Minimal call</strong></summary>

All three fields are required, so the minimal call is the whole call.

```hcl
module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = "eastus"
}
```

> ℹ️ What this actually does to the host is decided by the configuration, not here.
</details>

<details><summary><strong>2 · With the host group and host in the same configuration</strong></summary>

```hcl
resource "azurerm_dedicated_host_group" "this" {
  name                        = "dhg-prod"
  resource_group_name         = module.rg.name
  location                    = module.rg.location
  platform_fault_domain_count = 2
}

resource "azurerm_dedicated_host" "this" {
  name                    = "host-prod-01"
  dedicated_host_group_id = azurerm_dedicated_host_group.this.id
  location                = module.rg.location
  sku_name                = "DSv3-Type3"
  platform_fault_domain   = 0
}

module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = azurerm_dedicated_host.this.location
}
```

> 💡 Deriving `location` from the host removes a class of apply-time failure, since the two must match.
</details>

<details><summary><strong>3 · A host-scope maintenance configuration</strong></summary>

```hcl
module "maintenance_config" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-configuration.git?ref=v1.0.0"
  name                = "mc-host-monthly"
  resource_group_name = module.rg.name
  location            = module.rg.location

  # Host infrastructure, not guest patching.
  scope = "Host"

  window = {
    start_date_time = "2026-08-02 02:00"
    duration        = "03:55"
    time_zone       = "Eastern Standard Time"
    recur_every     = "1Month Second Sunday"
  }
}

module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = azurerm_dedicated_host.this.location
}
```

> ⚠️ The scope matters. A configuration built for in-guest patching does not apply to host infrastructure and the mismatch is rejected at apply.
</details>

<details><summary><strong>4 · Every host in a group with `for_each`</strong></summary>

```hcl
resource "azurerm_dedicated_host" "this" {
  for_each = { for i in range(3) : "host-prod-0${i + 1}" => i }

  name                    = each.key
  dedicated_host_group_id = azurerm_dedicated_host_group.this.id
  location                = module.rg.location
  sku_name                = "DSv3-Type3"
  platform_fault_domain   = each.value % 2
}

module "host_maintenance" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"
  for_each = azurerm_dedicated_host.this

  dedicated_host_id            = each.value.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = each.value.location
}
```

> 💡 One assignment per host. There is no group-level assignment resource, so a whole group means one instance per member.
</details>

<details><summary><strong>5 · Staggering hosts across two windows</strong></summary>

```hcl
# Fault domain 0 patches in an early window, fault domain 1 in a later one,
# so the group never loses all capacity at once.
module "host_maintenance_fd0" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"
  for_each = { for k, h in azurerm_dedicated_host.this : k => h if h.platform_fault_domain == 0 }

  dedicated_host_id            = each.value.id
  maintenance_configuration_id = var.mc_early_id
  location                     = each.value.location
}

module "host_maintenance_fd1" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"
  for_each = { for k, h in azurerm_dedicated_host.this : k => h if h.platform_fault_domain == 1 }

  dedicated_host_id            = each.value.id
  maintenance_configuration_id = var.mc_late_id
  location                     = each.value.location
}
```

> 🔒 This is the most valuable pattern in this module. Host maintenance can take a whole host offline, so splitting by fault domain keeps capacity available throughout.
</details>

<details><summary><strong>6 · Host and its guests are separate assignments</strong></summary>

```hcl
# Host infrastructure.
module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = var.mc_host_id
  location                     = azurerm_dedicated_host.this.location
}

# The guests running on it — a separate concern, separate resource.
module "vm_maintenance" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-virtual-machine.git?ref=v1.0.0"
  for_each = { app01 = var.vm_app01_id, app02 = var.vm_app02_id }

  virtual_machine_id           = each.value
  maintenance_configuration_id = var.mc_guest_id
  location                     = module.rg.location
}
```

> ⚠️ Assigning a configuration to a host does not patch the VMs on it. This is the single most common misconception about this resource.
</details>

<details><summary><strong>7 · Explicit timeouts (no `update` — the schema has none)</strong></summary>

```hcl
module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = azurerm_dedicated_host.this.location

  timeouts = {
    create = "30m"
    read   = "5m"
    delete = "30m"
  }
}
```

> ⚠️ Every field is force-new, so the provider exposes no `update` timeout. Passing one is a plan error, which is why this module's `timeouts` object omits it.
</details>

<details><summary><strong>8 · Moving a host to a different window</strong></summary>

```hcl
module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = var.mc_new_window_id # was var.mc_old_window_id
  location                     = azurerm_dedicated_host.this.location
}
```

> ⚠️ This destroys the old assignment and creates a new one, briefly leaving the host in no managed window. Apply outside an active window.
</details>

<details><summary><strong>9 · Taking a host out of the managed window</strong></summary>

```hcl
variable "host_under_maintenance_control" {
  description = "Set false to remove this host from the managed maintenance window."
  type        = bool
  default     = true
}

module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"
  count  = var.host_under_maintenance_control ? 1 : 0

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = azurerm_dedicated_host.this.location
}
```

> ⚠️ Removing the assignment returns the host to default platform maintenance behaviour. It does not mean the host is never serviced — it means you no longer choose when.
</details>

<details><summary><strong>10 · Auditing host membership</strong></summary>

```hcl
module "host_maintenance" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"
  for_each = azurerm_dedicated_host.this

  dedicated_host_id            = each.value.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = each.value.location
}

output "host_maintenance_membership" {
  description = "Which hosts are in the managed window, for the change record."
  value = {
    for k, m in module.host_maintenance : k => {
      assignment_id = m.id
      host_id       = m.dedicated_host_id
      configuration = m.maintenance_configuration_id
    }
  }
}
```

> 💡 Membership is explicit, so the output is the audit list.
</details>

<details><summary><strong>11 · Least-privilege RBAC for the operator</strong></summary>

```hcl
module "host_maintenance" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"

  dedicated_host_id            = azurerm_dedicated_host.this.id
  maintenance_configuration_id = module.maintenance_config.id
  location                     = azurerm_dedicated_host.this.location
}

# Scope the operator's permission to the host itself, not the resource group.
module "host_maintenance_rbac" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"
  scope  = module.host_maintenance.dedicated_host_id

  role_assignments = {
    maintenance_operator = {
      role_definition_name = "Contributor"
      principal_id         = var.maintenance_operator_principal_id
    }
  }
}
```

> 🔒 Because the assignment is a child of the host, host scope is sufficient — a resource-group-wide grant would be broader than needed.
</details>

<details><summary><strong>12 · 🏗️ End-to-end composition</strong></summary>

A resource group, a fault-domain-spread host group with two hosts, a host-scope configuration, staggered assignments, VMs on the hosts with their own guest configuration, and diagnostics.

```hcl
provider "azurerm" {
  features {}
}

module "rg" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-dedicated-prod"
  location = "eastus"
}

resource "azurerm_dedicated_host_group" "this" {
  name                        = "dhg-prod"
  resource_group_name         = module.rg.name
  location                    = module.rg.location
  platform_fault_domain_count = 2
  zone                        = "1"
}

resource "azurerm_dedicated_host" "this" {
  for_each = {
    "host-prod-01" = 0
    "host-prod-02" = 1
  }

  name                    = each.key
  dedicated_host_group_id = azurerm_dedicated_host_group.this.id
  location                = module.rg.location
  sku_name                = "DSv3-Type3"
  platform_fault_domain   = each.value
}

# Host infrastructure windows, staggered by fault domain.
module "mc_host_early" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-configuration.git?ref=v1.0.0"
  name                = "mc-host-early"
  resource_group_name = module.rg.name
  location            = module.rg.location
  scope               = "Host"

  window = {
    start_date_time = "2026-08-02 01:00"
    duration        = "03:55"
    time_zone       = "Eastern Standard Time"
    recur_every     = "1Month Second Sunday"
  }
}

module "mc_host_late" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-configuration.git?ref=v1.0.0"
  name                = "mc-host-late"
  resource_group_name = module.rg.name
  location            = module.rg.location
  scope               = "Host"

  window = {
    start_date_time = "2026-08-02 05:00"
    duration        = "03:55"
    time_zone       = "Eastern Standard Time"
    recur_every     = "1Month Second Sunday"
  }
}

module "host_maintenance_fd0" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"
  for_each = { for k, h in azurerm_dedicated_host.this : k => h if h.platform_fault_domain == 0 }

  dedicated_host_id            = each.value.id
  maintenance_configuration_id = module.mc_host_early.id
  location                     = each.value.location

  timeouts = { create = "30m", delete = "30m" }
}

module "host_maintenance_fd1" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-maintenance-assignment-dedicated-host.git?ref=v1.0.0"
  for_each = { for k, h in azurerm_dedicated_host.this : k => h if h.platform_fault_domain == 1 }

  dedicated_host_id            = each.value.id
  maintenance_configuration_id = module.mc_host_late.id
  location                     = each.value.location

  timeouts = { create = "30m", delete = "30m" }
}

module "law" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-log-analytics-workspace.git?ref=v1.0.0"
  name                = "law-dedicated-prod"
  resource_group_name = module.rg.name
  location            = module.rg.location
}

output "host_maintenance_membership" {
  value = merge(
    { for k, m in module.host_maintenance_fd0 : k => m.maintenance_configuration_id },
    { for k, m in module.host_maintenance_fd1 : k => m.maintenance_configuration_id },
  )
}
```

> 🔒 The fault-domain stagger is the whole design here: two windows four hours apart mean the host group never loses both fault domains at once. Note also that nothing in this composition patches the guest operating systems — VMs on these hosts need their own assignments via `terraform-azurerm-maintenance-assignment-virtual-machine`.
</details>

## 📥 Inputs

**Required**

| Name | Type | Description |
|---|---|---|
| `dedicated_host_id` | `string` | Resource ID of the Dedicated Host — must reach `…/hosts/<host>`, not the host group. Force-new. |
| `maintenance_configuration_id` | `string` | Resource ID of the Maintenance Configuration to assign. Force-new. |
| `location` | `string` | Region of the assignment record; must match the host's region. Force-new. |

**Optional**

| Name | Type | Default | Description |
|---|---|---|---|
| `timeouts` | `object` | `null` | create/read/delete durations — **no `update`**. |

<details><summary><strong>Full object() schemas</strong></summary>

```hcl
variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default = null
}
```

All three inputs are plain required strings — there is no enum to constrain and no nested structure to type. The `timeouts` object omits `update` because the resource has no update operation.
</details>

## 🧾 Outputs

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

There is no `name` output — this resource type has no `name` attribute. No output is sensitive.

## 🧠 Architecture Notes

- **Host maintenance is not guest patching.** This is the distinction that matters most about this resource. Assigning a configuration to a Dedicated Host governs the platform updates on the physical host; the VM operating systems running on it are enrolled separately. Getting this wrong produces a comfortable-looking configuration that patches nothing inside the guests.
- **The blast radius is hardware.** Host maintenance can make a whole host unavailable, taking every VM on it with it. That is why the fault-domain stagger in example 5 is the pattern worth copying — with all hosts in one window, a host group can lose everything simultaneously.
- **Fully immutable, so no update timeout.** All three fields force replacement, which is why `timeouts` carries only `create`, `read`, and `delete`. Including `update` would fail `terraform validate` against the real schema.
- **`dedicated_host_id` reaches the host, not the group.** There is no group-level assignment resource, so covering a whole group means one module instance per host.
- **The ID nests under the host.** `…/hostGroups/<group>/hosts/<host>/providers/Microsoft.Maintenance/configurationAssignments/<name>` — which conveniently makes the host itself a valid least-privilege RBAC scope.
- **The configuration's scope must suit host infrastructure.** A mismatch is not knowable at plan time and surfaces at apply.
- **Removing the assignment does not stop host maintenance.** It returns the host to default platform behaviour — you lose the choice of when, not the maintenance itself.
- **No name, no tags.** This ARM resource supports neither, so the universal tail here is `timeouts` only — a deliberate omission, not an oversight.

## 🧱 Design Principles

| Concern | Secure default (empty call) | Opt-out (caller types it) |
|---|---|---|
| Membership | exactly one named host per instance | add instances deliberately, one per host |
| Capacity during maintenance | not decided here — stagger across fault domains yourself | put all hosts in one window (not recommended) |
| Schedule and reboot behaviour | not decided here — owned by the configuration | set on `terraform-azurerm-maintenance-configuration` |
| Guest patching | explicitly out of scope | assign guests separately via the VM sibling |
| RBAC scope | the host itself is sufficient | a broader grant is possible but unnecessary |
| Mutability | none — every change is a replacement | not permitted |
| Secrets | none accepted, none emitted | not permitted |

## 🚀 Runbook

```powershell
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module with `?ref=v1.0.0` — never a branch.
- This is plan-only during authoring; a human runs `terraform plan` / `apply` from CI against real credentials.
- The caller supplies `provider "azurerm" { features {} }`, auth, and the target subscription.
- Apply a change to `maintenance_configuration_id` outside an active maintenance window, since the replacement briefly leaves the host unassigned.
- Before putting a whole host group into one window, confirm the workload can tolerate losing that much capacity at once.

## 🧪 Testing

The offline proof gate — no cloud, no backend:

- `terraform init -backend=false` resolves the pinned `azurerm ~> 4.0` provider.
- `terraform validate` proves the configuration is type-correct against the provider schema, including that `timeouts` has no `update` member.
- `terraform fmt -check` enforces canonical formatting.

What only `terraform plan` / `apply` (run by a human, from CI) exercises: whether the configuration's `scope` suits host infrastructure, whether `dedicated_host_id` really points at a host rather than a group, whether `location` matches, `Microsoft.Maintenance` provider registration, and RBAC at the host's scope.

## 💬 Example Output

```console
$ terraform output
dedicated_host_id            = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-dedicated-prod/providers/Microsoft.Compute/hostGroups/dhg-prod/hosts/host-prod-01"
id                           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-dedicated-prod/providers/Microsoft.Compute/hostGroups/dhg-prod/hosts/host-prod-01/providers/Microsoft.Maintenance/configurationAssignments/mc-host-early"
location                     = "eastus"
maintenance_configuration_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-dedicated-prod/providers/Microsoft.Maintenance/maintenanceConfigurations/mc-host-early"
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Apply fails: invalid host ID | Passed a host-group ID instead of a host ID | `dedicated_host_id` must reach `…/hostGroups/<group>/hosts/<host>`. |
| An `update` timeout you set is **silently ignored**, with no error | This module's `timeouts` is a typed object with no `update` attribute, and Terraform's object-type conversion **discards undeclared keys without raising anything**. The `Unsupported argument: update` diagnostic exists, but only inside a `resource` block's own `timeouts` -- which a module caller never writes. | Do not set `update`; there is no update operation to time out. Nothing will warn you, so check the key is absent rather than relying on a plan error. |
| Assignment replaces on a small edit | Every field is force-new | Expected; plan the recreate outside a maintenance window. |
| Apply fails on region | `location` is not the host's region | Wire `location` from the host resource's `location`. |
| Apply fails: configuration scope mismatch | The configuration was built for guest patching | Use a host-appropriate scope on the configuration. |
| Guest operating systems are never patched | Host assignment does not cover guests | Assign the VMs separately via `terraform-azurerm-maintenance-assignment-virtual-machine`. |
| Whole host group unavailable during a window | Every host shares one configuration | Stagger hosts across two configurations by fault domain. |
| Authorization error | Missing `configurationAssignments/write` at the host scope | Grant Contributor at the host (or resource group), or a custom role with the assignment actions. |
| Removed the assignment and the host was still serviced | Removal returns the host to default platform behaviour | Managed windows control *when*, not *whether*. |

## 🔗 Related Docs

- [azurerm_maintenance_assignment_dedicated_host (provider registry)](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/maintenance_assignment_dedicated_host)
- [Microsoft Learn — Azure Dedicated Host](https://learn.microsoft.com/azure/virtual-machines/dedicated-hosts)
- [Microsoft Learn — Maintenance control for Azure Dedicated Host](https://learn.microsoft.com/azure/virtual-machines/maintenance-control)
- Sibling module: `terraform-azurerm-maintenance-configuration`
- Sibling module: `terraform-azurerm-dedicated-host` — the host this assignment targets, which emits the `id` consumed as `dedicated_host_id` (and `terraform-azurerm-dedicated-host-group` above it, whose `location` should be reused here)
- Sibling module: `terraform-azurerm-maintenance-assignment-virtual-machine`
- Sibling module: `terraform-azurerm-maintenance-assignment-virtual-machine-scale-set`
- Sibling module: `terraform-azurerm-maintenance-assignment-dynamic-scope`
- This module's `SCOPE.md`

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
