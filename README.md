# 🟧 AWS **Security Hub** Terraform Module

> **Turns on centralized cloud-security-posture management in one call — the singleton account enablement (the keystone) plus the FSBP + CIS standards baseline, additional standards, third-party product subscriptions, a cross-Region finding aggregator, and custom insights, all correctly ordered and secure-by-default.** Built for the AWS provider **v6.x**.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC)](https://www.terraform.io)
[![aws](https://img.shields.io/badge/aws-6.x-FF9900)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![type](https://img.shields.io/badge/type-composite-8957E5)](#)
[![resources](https://img.shields.io/badge/resources-5-2E7D32)](#)

---

## 🧩 Overview

- 🛡️ **Posture management, fully wired.** Creates `aws_securityhub_account` (the keystone) plus everything meaningless without it: additional standards subscriptions, third-party product subscriptions, a cross-Region finding aggregator, and custom insights.
- 🟢 **On by default with the AWS-recommended baseline.** The secure default enables the hub, auto-subscribes the standards AWS designates as default — **AWS Foundational Security Best Practices (FSBP)** *and* **CIS AWS Foundations** — turns on **auto-enable of new controls**, and uses **consolidated control findings** (`SECURITY_CONTROL`) so one control check produces one finding across standards.
- 🔁 **Correct ordering, automatically.** Every child depends on the account, so Terraform's dependency graph encodes `account → standards / products / aggregator / insights` and tears down in reverse on destroy.
- 🌎 **Cross-Region single pane.** An optional finding aggregator, created in the **home Region**, pulls findings from linked Regions into one view (`ALL_REGIONS` / `ALL_REGIONS_EXCEPT_SPECIFIED` / `SPECIFIED_REGIONS`).
- 🧮 **Collections as data.** `standards`, `product_subscriptions`, and `insights` are `map(object(...))` collections rendered with `for_each` — keyed by stable caller strings; `finding_aggregator` is an optional single object rendered via a guarded `for_each`.
- 🔎 **Rich insights schema.** Custom insights expose a curated, deeply-typed subset of the provider's ~93 finding-filter fields (string / number / date / map / IP / keyword categories), rendered as `dynamic` blocks.
- 🧲 **Aggregation plane, not a sensor.** Security Hub **ingests** findings from sibling services — GuardDuty, AWS Config, Inspector, Macie — once they are enabled in the account; this module deliberately does **not** configure those (see `terraform-aws-guardduty`, `terraform-aws-config`).
- 🏷️ **No taggable resource here.** No Security Hub CSPM resource in the `hashicorp/aws` provider accepts `tags`; `var.tags` is retained for **interface consistency** only and is echoed by `tags_all` — it is **not** applied to any resource (see Architecture Notes).

> 💡 **Why it matters:** Security Hub is the account's compliance-and-posture aggregation plane — it scores resources against FSBP, CIS, PCI DSS, and NIST controls and consolidates findings from every other security service into one prioritized view. For an FI under regulatory oversight handling PII, a hub that is enabled, running the AWS-recommended standards, staying current with new controls, and aggregating cross-Region is the difference between a single auditable posture and a fragmented per-Region blind spot. One consistent module keeps that posture identical across every account and Region.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

`terraform-aws-security-hub` is a **security aggregator** — it sits *downstream* of the detection/compliance sensors (it ingests their findings) and *upstream* of finding-driven response. It consumes nothing structurally; siblings feed it findings once they are enabled in the account.

```mermaid
flowchart LR
 gd["terraform-aws-guardduty<br/>threat findings"]
 cfg["terraform-aws-config<br/>config-backed controls"]
 insp["Inspector / Macie<br/>(account opt-in)"]
 hub["terraform-aws-security-hub"]
 eb["terraform-aws-eventbridge<br/>finding-driven response"]
 sns["SNS / ticketing<br/>(by arn)"]

 gd -.->|"findings"| hub
 cfg -.->|"control evaluations"| hub
 insp -.->|"findings"| hub
 hub -->|"aggregated findings"| eb
 eb -->|"notify / remediate"| sns

 style hub fill:#FF9900,color:#fff,stroke:#cc7a00,stroke-width:2px
```

---

## 🧬 What this module builds

```mermaid
flowchart TD
 subgraph mod["terraform-aws-security-hub"]
 acct["aws_securityhub_account.this<br/>(keystone)<br/>enable + default standards + auto-enable controls"]
 std["aws_securityhub_standards_subscription.this<br/>for_each standards (additional)"]
 prod["aws_securityhub_product_subscription.this<br/>for_each product_subscriptions"]
 agg["aws_securityhub_finding_aggregator.this<br/>optional, guarded for_each"]
 ins["aws_securityhub_insight.this<br/>for_each insights"]
 end

 acct --> std
 acct --> prod
 acct --> agg
 acct --> ins

 style acct fill:#FF9900,color:#fff,stroke:#cc7a00,stroke-width:2px
 style agg stroke-dasharray: 5 5
 style prod stroke-dasharray: 5 5
 style ins stroke-dasharray: 5 5
```

| Resource | Count | Created when |
|---|---|---|
| `aws_securityhub_account.this` | 1 | always (keystone; **one per account per Region**) |
| `aws_securityhub_standards_subscription.this` | 0..N | one per `standards` entry (**additional** standards only) |
| `aws_securityhub_product_subscription.this` | 0..N | one per `product_subscriptions` entry |
| `aws_securityhub_finding_aggregator.this` | 0 or 1 | `finding_aggregator != null` |
| `aws_securityhub_insight.this` | 0..N | one per `insights` entry |

> ℹ️ **FSBP + CIS are not standards-subscription resources.** When `enable_default_standards = true` (the default), the **account** keystone auto-subscribes the FSBP + CIS pair. Listing them again in `standards` would double-subscribe and conflict — the `standards` map is reserved for standards *beyond* that pair (PCI DSS, NIST, CIS v3.x, etc.).

---

## ✅ Provider / Versions

| Requirement | Version |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/aws` | `>= 6.0, < 7.0` |

The module declares only a `required_providers` block (`providers.tf`) and inherits the configured provider. There is **no `provider {}` block** and **no credential variable** — credentials resolve through the standard AWS chain at the root/pipeline level (env vars → SSO/shared credentials → `assume_role` → instance profile / IRSA → OIDC web identity). Security Hub is **regional and per-account**: the account enablement and every child are created in the inherited provider's Region. To cover multiple Regions, instantiate this module once per Region with provider aliases; the cross-Region aggregator lives in the designated home Region.

---

## 🔑 Required IAM Permissions

Least-privilege actions the **Terraform execution identity** needs to manage this module.

| Action | Required for | Notes |
|---|---|---|
| `securityhub:EnableSecurityHub`, `securityhub:DisableSecurityHub`, `securityhub:DescribeHub` | Account enablement (keystone) | One hub per account per Region |
| `securityhub:UpdateSecurityHubConfiguration` | `auto_enable_controls` / `control_finding_generator` updates | Account-level toggles |
| `securityhub:BatchEnableStandards`, `securityhub:BatchDisableStandards`, `securityhub:GetEnabledStandards` | Standards subscriptions (incl. auto-enabled FSBP + CIS) | Only the `standards` map drives explicit subscriptions |
| `securityhub:EnableImportFindingsForProduct`, `securityhub:DisableImportFindingsForProduct`, `securityhub:ListEnabledProductsForImport` | Product subscriptions | Only when `product_subscriptions` is set |
| `securityhub:CreateFindingAggregator`, `securityhub:UpdateFindingAggregator`, `securityhub:DeleteFindingAggregator`, `securityhub:GetFindingAggregator` | Cross-Region finding aggregator | Only when `finding_aggregator` is set; create in the home Region |
| `securityhub:CreateInsight`, `securityhub:UpdateInsight`, `securityhub:DeleteInsight`, `securityhub:GetInsights` | Custom insights | Only when `insights` is set |
| `iam:CreateServiceLinkedRole` | SLR auto-creation for `securityhub.amazonaws.com` | First enablement only |
| `securityhub:EnableOrganizationAdminAccount` | Org-wide delegated administrator | Management account only; optional (out of module scope) |

> 🔒 **No tagging actions are required.** No Security Hub CSPM resource managed here is taggable, so the module needs **no** `securityhub:TagResource` / `UntagResource` / `ListTagsForResource`.

> ℹ️ **No `iam:PassRole`.** Security Hub uses a service-linked role it manages itself; this module passes no IAM role.

---

## 📋 AWS Prerequisites

- **Service-linked role.** Enabling Security Hub auto-creates the Security Hub CSPM service-linked role (classic CSPM: `AWSServiceRoleForSecurityHub`; the newer unified Security Hub uses `AWSServiceRoleForSecurityHubV2`) via `iam:CreateServiceLinkedRole`. No customer role is passed. See [Using service-linked roles for Security Hub](https://docs.aws.amazon.com/securityhub/latest/userguide/using-service-linked-roles.html).
- **Per-account, per-Region enablement.** Security Hub is enabled in each account and Region independently. `aws_securityhub_account` is a **singleton** — instantiate this module **once per account+Region**. Standards, products, aggregator, and insights all require the account to exist first (the module orders this automatically).
- **AWS Config is a control prerequisite.** Many Security Hub controls evaluate AWS Config-recorded resource configurations. Config **resource recording must be enabled** for those controls to return data; without it they report `NO_DATA`. Wire `terraform-aws-config`. Security Hub generates *service-linked* Config rules for its controls, and those rules **do not** count against the AWS Config managed-rule quota. See [Prerequisites for enabling Security Hub standards](https://docs.aws.amazon.com/securityhub/latest/userguide/securityhub-setup-prereqs.html).
- **Standards are subscribed by full ARN.** Standard ARNs are **Region-specific for some standards and partition-global for others** (e.g. FSBP / CIS v3.x / PCI v4 / NIST embed a Region; CIS v1.2.0 is a Region-less `ruleset`), so the caller passes the complete ARN — the module does **not** compose it from a slug. Common ARNs are documented in the `standards` variable heredoc.
- **Product subscriptions use catalog ARNs.** `product_arn` comes from the Security Hub product catalog (`aws securityhub describe-products`) and is Region-specific. AWS-native sources (GuardDuty, Inspector, Macie, Config, IAM Access Analyzer) auto-integrate once enabled and usually need **no** explicit subscription — use `product_subscriptions` mainly for partner products.
- **Cross-Region aggregator** is created in the designated **home Region**; linked Regions feed findings into it. Exactly one aggregator is supported per account.
- **Organization-wide (optional).** Multi-account Security Hub requires AWS Organizations and a **delegated administrator** (`securityhub:EnableOrganizationAdminAccount` from the management account). That delegation is a prerequisite, not managed here. For organization member accounts, `auto_enable_controls` and `control_finding_generator` can only be changed in the administrator account.
- **Quotas** (Region-specific; see [Security Hub quotas](https://docs.aws.amazon.com/securityhub/latest/userguide/securityhub-quotas.html)): soft limits on **enabled standards** and **custom insights** per account; **one finding aggregator** per account.

---

## 📁 Module Structure

```
terraform-aws-security-hub/
├── providers.tf # required_providers (aws >= 6.0, < 7.0); no provider block
├── variables.tf # enable_default_standards → auto_enable_controls → control_finding_generator → standards → product_subscriptions → finding_aggregator → insights → tags → timeouts
├── main.tf # account (this) → standards / products / aggregator / insights
├── outputs.tf # id + arn + standards/product/aggregator/insight attrs + tags_all (echo)
├── README.md # this file
└── SCOPE.md # in/out-of-scope, IAM permissions, prerequisites, gotchas
```

---

## ⚙️ Quick Start

Smallest secure call — hub on, FSBP + CIS auto-subscribed, new controls auto-enabled, consolidated findings:

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  # Secure defaults already on:
  # enable_default_standards = true (FSBP + CIS)
  # auto_enable_controls = true
  # control_finding_generator = "SECURITY_CONTROL"
  # No further input needed for the single-Region baseline.
}
```

> ⚠️ Pin the source with `?ref=v1.0.0` — never a branch.

---

## 🔌 Cross-Module Contract

### Consumes

Security Hub **ingests** from sibling services rather than taking structural inputs; the only true inputs are partner product ARNs.

| Input | Type | Source |
|---|---|---|
| *(implicit)* GuardDuty detector enabled | — | `terraform-aws-guardduty` (findings auto-feed once enabled) |
| *(implicit)* AWS Config recorder enabled | — | `terraform-aws-config` (config-backed controls) |
| `product_subscriptions[*].product_arn` | `string` (catalog product ARN) | AWS / partner product catalog |
| `standards[*].standards_arn` | `string` (full standard ARN) | AWS standards catalog |

### Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Hub id — the AWS account id where Security Hub is enabled for this Region | references / audit |
| `arn` | Hub ARN (`arn:<partition>:securityhub:<region>:<account>:hub/default`) — cross-resource reference type | governance / audit |
| `standards_subscription_arns` | Map of standards label → subscription ARN (additional standards only) | compliance reporting |
| `product_subscription_arns` | Map of product label → product-subscription ARN | integration audit |
| `finding_aggregator_id` / `finding_aggregator_arn` | Cross-Region aggregator id / ARN (`null` when unconfigured) | multi-Region views |
| `insight_arns` | Map of insight name → insight ARN | dashboards |
| `tags_all` | **Echo of `var.tags` only** — not a real merged tag set (no taggable resource) | interface consistency |

---

## 📚 Example Library

<details>
<summary><strong>1 · Minimal secure baseline (hub on, FSBP + CIS, auto-enable, consolidated)</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  # enable_default_standards = true, auto_enable_controls = true,
  # control_finding_generator = "SECURITY_CONTROL" — all defaults.
}
```
</details>

<details>
<summary><strong>2 · Tags (interface only — NOT applied to any resource)</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  tags = {
    Environment = "prod"
    DataClass   = "internal"
  }
}
# module.security_hub.tags_all == { Environment, DataClass } — a plain echo of var.tags.
# No Security Hub CSPM resource is taggable, so these tags are NOT written to AWS and
# do NOT merge with provider default_tags. Tag the export bucket / KMS key in their own modules.
```
</details>

<details>
<summary><strong>3 · Add PCI DSS on top of the FSBP + CIS baseline</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  # FSBP + CIS still auto-subscribed via enable_default_standards (default true).
  standards = {
    "pci-dss-v4" = {
      standards_arn = "arn:aws:securityhub:us-east-1::standards/pci-dss/v/4.0.1"
    }
  }
  # Do NOT list FSBP or CIS here while enable_default_standards = true — they would double-subscribe.
}
```
</details>

<details>
<summary><strong>4 · Add NIST SP 800-53 Rev. 5 and CIS v3.0 (additional standards)</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  standards = {
    "nist-800-53-rev5" = { standards_arn = "arn:aws:securityhub:us-east-1::standards/nist-800-53/v/5.0.0" }
    "cis-v3-0"         = { standards_arn = "arn:aws:securityhub:us-east-1::standards/cis-aws-foundations-benchmark/v/3.0.0" }
  }
  # Substitute your Region in each ARN where the format embeds one.
}
```
</details>

<details>
<summary><strong>5 · Subscribe a third-party (partner) product for finding import</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  product_subscriptions = {
    "partner-xyz" = {
      product_arn = "arn:aws:securityhub:us-east-1:123456789012:product/partner/solution"
    }
  }
  # AWS-native sources (GuardDuty/Inspector/Macie/Config) auto-integrate once enabled — no entry needed.
}
```
</details>

<details>
<summary><strong>6 · Cross-Region finding aggregator — all Regions (recommended for multi-Region accounts)</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  finding_aggregator = {
    linking_mode = "ALL_REGIONS" # includes new Regions you opt into later
  }
  # Create this in your designated HOME Region; linked Regions feed findings into it.
}
```
</details>

<details>
<summary><strong>7 · Aggregator — only specified Regions</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  finding_aggregator = {
    linking_mode      = "SPECIFIED_REGIONS"
    specified_regions = ["us-east-1", "us-west-2", "eu-west-1"]
  }
  # specified_regions is REQUIRED (non-empty) for SPECIFIED_REGIONS and ALL_REGIONS_EXCEPT_SPECIFIED.
}
```
</details>

<details>
<summary><strong>8 · Custom insight — active critical findings grouped by account</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  insights = {
    "active-critical-by-account" = {
      group_by_attribute = "AwsAccountId"
      filters = {
        severity_label = [{ comparison = "EQUALS", value = "CRITICAL" }]
        record_state   = [{ comparison = "EQUALS", value = "ACTIVE" }]
      }
    }
  }
}
```
</details>

<details>
<summary><strong>9 · Custom insight — failed controls by resource type</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  insights = {
    "failed-controls-by-resource" = {
      group_by_attribute = "ResourceType"
      filters = {
        compliance_status = [{ comparison = "EQUALS", value = "FAILED" }]
        workflow_status   = [{ comparison = "EQUALS", value = "NEW" }]
      }
    }
  }
}
```
</details>

<details>
<summary><strong>10 · Custom insight — relative date + map filter</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  insights = {
    "recent-high-prod-findings" = {
      group_by_attribute = "ResourceId"
      filters = {
        severity_label = [{ comparison = "EQUALS", value = "HIGH" }]
        created_at     = [{ date_range = { unit = "DAYS", value = 7 } }] # relative window
        resource_tags  = [{ comparison = "EQUALS", key = "Environment", value = "prod" }]
      }
    }
  }
  # Date filters take EITHER an absolute start/end OR a relative date_range — not both.
}
```
</details>

<details>
<summary><strong>11 · Standards-subscription timeouts (subscribe/unsubscribe can take minutes)</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  standards = {
    "pci-dss-v4" = { standards_arn = "arn:aws:securityhub:us-east-1::standards/pci-dss/v/4.0.1" }
  }
  timeouts = { create = "10m", delete = "10m" } # apply to standards subscriptions only
}
```
</details>

<details>
<summary><strong>12 · Secure-by-default opt-out — manage standards centrally (documented exception)</strong></summary>

```hcl
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  # Exception: standards are governed by a delegated-admin account, so don't auto-subscribe here.
  enable_default_standards = false # FSBP + CIS NOT auto-subscribed (discouraged standalone)
  auto_enable_controls     = false # freeze the control set (drifts behind new AWS controls)
  # Both can only be changed from the administrator account for org member accounts.
}
```
</details>

<details>
<summary><strong>13 · Multi-Region coverage with provider aliases (+ home-Region aggregator)</strong></summary>

```hcl
# Security Hub is per-account, per-Region. Instantiate once per Region; aggregate in the home Region.
provider "aws" { region = "us-east-1" } # home Region
provider "aws" {
  alias  = "west"
  region = "us-west-2"
}

module "security_hub_use1" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  finding_aggregator = { linking_mode = "ALL_REGIONS" } # aggregator lives in the home Region
}

module "security_hub_usw2" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"
  providers = { aws = aws.west }
  # No aggregator in linked Regions — they feed the home-Region aggregator above.
}
```
</details>

<details>
<summary><strong>14 · End-to-end composition — sensors + hub + cross-Region aggregation + insights</strong></summary>

```hcl
# Threat-detection sensor (findings auto-feed Security Hub once enabled)
module "guardduty" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-guardduty?ref=v1.0.0"
}

# Config recorder — backs the config-dependent Security Hub controls
module "config" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-config?ref=v1.0.0"
}

# This module — hub on, FSBP + CIS + PCI, cross-Region aggregation, triage insight
module "security_hub" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-security-hub?ref=v1.0.0"

  standards = {
    "pci-dss-v4" = { standards_arn = "arn:aws:securityhub:us-east-1::standards/pci-dss/v/4.0.1" }
  }

  finding_aggregator = { linking_mode = "ALL_REGIONS" }

  insights = {
    "active-critical-by-account" = {
      group_by_attribute = "AwsAccountId"
      filters = {
        severity_label = [{ comparison = "EQUALS", value = "CRITICAL" }]
        record_state   = [{ comparison = "EQUALS", value = "ACTIVE" }]
      }
    }
  }

  # GuardDuty/Config feed findings implicitly once enabled — no explicit wiring needed.
  # Ensure they settle first if you depend on their findings in the same apply:
  # depends_on = [module.guardduty, module.config]
}
```
</details>

---

## 📥 Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `enable_default_standards` | `bool` | `true` | Auto-subscribe the AWS-designated default standards (**FSBP + CIS**). `false` only with a documented exception. |
| `auto_enable_controls` | `bool` | `true` | Auto-enable new controls as AWS adds them. `false` freezes the set (drifts behind). |
| `control_finding_generator` | `string` | `"SECURITY_CONTROL"` | `SECURITY_CONTROL` (consolidated, recommended) or `STANDARD_CONTROL` (legacy, duplicated). |
| `standards` | `map(object({...}))` | `{}` | **Additional** standards keyed by label; each supplies a full `standards_arn`. Do **not** list FSBP/CIS while defaults are on. |
| `product_subscriptions` | `map(object({...}))` | `{}` | Third-party product integrations keyed by label; each supplies a catalog `product_arn`. |
| `finding_aggregator` | `object({...})` | `null` | Optional cross-Region aggregator; `linking_mode` (+ `specified_regions` for the EXCEPT/SPECIFIED modes). |
| `insights` | `map(object({...}))` | `{}` | Custom insights keyed by name; `group_by_attribute` + a deeply-typed `filters` object (string/number/date/map/IP/keyword). |
| `tags` | `map(string)` | `{}` | **Interface only** — not applied to any resource (no taggable Security Hub CSPM resource). Echoed by `tags_all`. |
| `timeouts` | `object({...})` | `{}` | Create/delete timeouts — apply to **standards subscriptions** only. |

See `variables.tf` for full heredoc schemas and validation rules.

---

## 🧾 Outputs

| Name | Description |
|---|---|
| `id` | Hub id — the AWS account id where Security Hub is enabled for this Region. |
| `arn` | Hub ARN (`arn:<partition>:securityhub:<region>:<account>:hub/default`). |
| `standards_subscription_arns` | Map of standards label → subscription ARN (additional standards only; FSBP/CIS not represented). |
| `product_subscription_arns` | Map of product label → product-subscription ARN. |
| `finding_aggregator_id` | Cross-Region aggregator id, or `null` when unconfigured. |
| `finding_aggregator_arn` | Cross-Region aggregator ARN, or `null` when unconfigured. |
| `insight_arns` | Map of insight name → insight ARN. |
| `tags_all` | **Echo of `var.tags` only** — not a merged tag set; no taggable resource exists here. |

---

## 🧠 Architecture Notes

- **ID format.** The hub `id` is the **AWS account id** in which Security Hub is enabled for the Region (e.g. `123456789012`). The standards-subscription resource id is the full standards ARN; the insight id and the product-subscription id are their respective ARNs; the finding aggregator id is the aggregator ARN.
- **ARN format.** The hub ARN is `arn:<partition>:securityhub:<region>:<account-id>:hub/default` — this is the **cross-resource reference type**. Standards subscriptions, product subscriptions, the aggregator, and insights each expose their own ARN, surfaced as the per-collection ARN maps / scalar aggregator outputs.
- **Force-new fields.** A standards entry's `standards_arn` is **FORCE-NEW** — changing it destroys and re-subscribes. A product entry's `product_arn` is FORCE-NEW. An insight's `name` (the map key) is FORCE-NEW — renaming a key recreates the insight. The aggregator's `linking_mode` is mutable in place. On the account keystone, `enable_default_standards`, `auto_enable_controls`, and `control_finding_generator` are **mutable** in place.
- **`tags` ↔ `tags_all` ↔ `default_tags`.** **None of the Security Hub CSPM resources in `hashicorp/aws` accept `tags`** — not the account, standards/product subscriptions, finding aggregator, or insight. (Only the separate unified `aws_securityhub_account_v2` supports tags, and it is out of scope here.) `var.tags` is therefore **not written to any resource**; `tags_all` is a plain **echo** of `var.tags` and does **not** include provider `default_tags`, because there is no taggable resource to merge onto. Tag Security Hub-adjacent resources (a findings-export S3 bucket, a KMS key) in their own modules.
- **Eventual consistency.** Standards subscriptions can take **several minutes** to subscribe/unsubscribe (hence the `timeouts` on that resource). Cross-Region aggregation and product-finding import propagate asynchronously after apply. A standard subscribed immediately after enabling the hub can transiently fail if enablement hasn't propagated — the `depends_on` ordering plus retry handles this.
- **Destroy ordering.** Reverses creation: standards, products, aggregator, and insights are removed before the account is disabled. **Disabling Security Hub deletes findings and disables all standards/controls** — treat account destroy as irreversible from an audit standpoint.
- **us-east-1 globals.** N/A — Security Hub is a **regional, per-account** service with no global-resource coupling. There is **no `region` variable**; the hub lives in the inherited provider's Region. For multi-Region coverage, use one module instance per Region via provider aliases (example 13), with the aggregator in the home Region.

---

## 🧱 Design Principles

Secure-by-default posture and every opt-out, explicitly:

| Posture | Default | Opt-out |
|---|---|---|
| Account enablement | enabled (the keystone) | destroying the module disables the hub (discouraged; deletes findings) |
| Default standards | **FSBP + CIS** auto-subscribed (`enable_default_standards = true`) | `enable_default_standards = false` (documented exception) |
| Additional standards | none beyond FSBP + CIS | add full ARNs to `standards` (PCI DSS, NIST, CIS v3.x, …) |
| Auto-enable new controls | `auto_enable_controls = true` (stay current automatically) | `false` (freezes the set; drifts behind new AWS controls) |
| Consolidated findings | `control_finding_generator = "SECURITY_CONTROL"` (fewer duplicates) | `"STANDARD_CONTROL"` (legacy; one finding per standard) |
| Cross-Region aggregation | recommended for multi-Region accounts | omit `finding_aggregator` (single-Region operation) |

> The module bakes in *posture* (hub on, AWS-recommended standards, auto-enable, consolidated findings) and leaves *scope choices* (which **additional** standards, which **partner** products, which **insights**, whether to aggregate cross-Region) to the caller — those are governance decisions owned by the security team.

Other principles:
- **One composite, one keystone.** The account owns only what is meaningless without it (standards, products, aggregator, insights). The **sensors** (GuardDuty, Config, Inspector, Macie) and finding **routing** (SNS, EventBridge) are deliberately out of scope — Security Hub is the *aggregation plane*, not the sensor or the responder.
- **`for_each`, never `count`,** for every collection — keyed by stable caller strings so reorders don't churn the plan.
- **FSBP + CIS via the account, not subscription resources.** The default pair is auto-enabled on the keystone; the `standards` map is for *additional* standards only, avoiding double-subscribe conflicts.
- **Primary outputs `id` + `arn`**, plus per-collection ARN maps and the scalar aggregator id/ARN. `tags_all` is an interface-only echo (no taggable resource).

---

## 🚀 Runbook

```powershell
# Validate without backend or credentials
terraform init -backend=false
terraform validate
terraform fmt -check
```

> `plan` / `apply` require valid AWS credentials (profile / SSO / OIDC) resolved through the standard provider chain, a configured Region, and the IAM actions listed above. Config-backed controls return data only once AWS Config resource recording is enabled in the account.

> ⚠️ Always pin the module source with `?ref=v1.0.0` — never a branch.

---

## 🧪 Testing

- `terraform init -backend=false && terraform validate` — schema + reference integrity.
- `terraform fmt -check` — canonical formatting.
- `terraform plan` against a sandbox account to confirm the account enables and any standards/products/aggregator/insights materialize in the correct order.
- Assert `module.security_hub.id`, `arn`, and (if configured) `standards_subscription_arns` / `finding_aggregator_arn` / `insight_arns` in your root-module test harness.
- After apply, confirm in the console / CLI (`aws securityhub describe-hub`, `aws securityhub get-enabled-standards`) that the hub is enabled and the expected standards are subscribed.

---

## 💬 Example Output

```text
module.security_hub.aws_securityhub_account.this: Creation complete after 4s [id=123456789012]
module.security_hub.aws_securityhub_standards_subscription.this["pci-dss-v4"]: Creation complete after 2m13s
module.security_hub.aws_securityhub_finding_aggregator.this["this"]: Creation complete after 3s
module.security_hub.aws_securityhub_insight.this["active-critical-by-account"]: Creation complete after 1s

Outputs:
id = "123456789012"
arn = "arn:aws:securityhub:us-east-1:123456789012:hub/default"
finding_aggregator_arn = "arn:aws:securityhub:us-east-1:123456789012:finding-aggregator/abcd1234-..."
standards_subscription_arns = {
 "pci-dss-v4" = "arn:aws:securityhub:us-east-1:123456789012:subscription/pci-dss/v/4.0.1"
}
insight_arns = {
 "active-critical-by-account" = "arn:aws:securityhub:us-east-1:123456789012:insight/123456789012/custom/abcd-..."
}
tags_all = {} # echo of var.tags — NOT applied to any resource
```

---

## 🔍 Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `ResourceConflictException: Account... is already subscribed to Security Hub` | A hub already exists in this account+Region (singleton) | Import the existing account resource, or manage Security Hub from a single module instance per Region |
| `InvalidInputException` / conflict subscribing FSBP or CIS via `standards` | Those standards are already auto-subscribed by `enable_default_standards` | Remove FSBP/CIS from `standards`, or set `enable_default_standards = false` and manage all standards explicitly |
| `InvalidAccessException` enabling standards or controls | Security Hub not enabled yet, or this is a member account changing admin-only settings | Let the module order `account → standards`; change `auto_enable_controls` / `control_finding_generator` from the administrator account |
| Standard subscription `standards_arn` rejected | Wrong ARN form (Region-specific vs partition-global), or wrong Region | Use the exact ARN for the standard/version; substitute your Region where the format embeds one |
| Controls report `NO_DATA` / `Not available` | AWS Config resource recording isn't enabled | Enable Config (`terraform-aws-config`); config-backed controls need recorded resource state |
| `finding_aggregator` plan error — `specified_regions` required | `linking_mode` is `SPECIFIED_REGIONS` / `ALL_REGIONS_EXCEPT_SPECIFIED` with empty regions | Provide a non-empty `specified_regions`; use `ALL_REGIONS` to omit it |
| Second finding aggregator fails | Only **one** aggregator per account | Create the aggregator in the home Region only; linked Regions feed it |
| `AccessDeniedException` enabling the hub | Terraform identity lacks `securityhub:EnableSecurityHub` or `iam:CreateServiceLinkedRole` | Grant the enablement actions and SLR creation for `securityhub.amazonaws.com` |
| `var.tags` not appearing on resources / in the console | No Security Hub CSPM resource is taggable | Expected — `tags` is interface-only here; tag the export bucket / KMS key in their own modules |
| Insight recreated every plan | Insight `name` (the map key) is FORCE-NEW | Keep map keys stable; change `group_by_attribute` / `filters` in place instead of renaming |
| Findings disappear after a destroy | Disabling the hub deletes findings and disables standards | Treat account destroy as irreversible for audit; avoid disabling in production |

---

## 🔗 Related Docs

- [Setting up AWS Security Hub (prerequisites)](https://docs.aws.amazon.com/securityhub/latest/userguide/securityhub-setup-prereqs.html)
- [Using service-linked roles for Security Hub](https://docs.aws.amazon.com/securityhub/latest/userguide/using-service-linked-roles.html)
- [Enabling and configuring security standards](https://docs.aws.amazon.com/securityhub/latest/userguide/enable-standards.html)
- [Cross-Region aggregation](https://docs.aws.amazon.com/securityhub/latest/userguide/finding-aggregation.html)
- [Security Hub quotas](https://docs.aws.amazon.com/securityhub/latest/userguide/securityhub-quotas.html)
- [Managing administrator and member accounts (delegated administrator)](https://docs.aws.amazon.com/securityhub/latest/userguide/securityhub-accounts.html)
- Terraform: [`aws_securityhub_account`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_account) · [`aws_securityhub_standards_subscription`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_standards_subscription) · [`aws_securityhub_product_subscription`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_product_subscription) · [`aws_securityhub_finding_aggregator`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_finding_aggregator) · [`aws_securityhub_insight`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_insight)
- Sibling modules: `terraform-aws-guardduty`, `terraform-aws-config`, `terraform-aws-eventbridge`, `terraform-aws-s3-bucket`, `terraform-aws-kms`
- Module internals: `SCOPE.md`

---

> 🧡 *"Infrastructure as Code should be standardized, consistent, and secure."*
