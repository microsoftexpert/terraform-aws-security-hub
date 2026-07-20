# terraform-aws-security-hub — SCOPE

Composite module for AWS Security Hub: account enablement, security-standards subscriptions
(CIS AWS Foundations, AWS Foundational Security Best Practices, PCI DSS), third-party product
subscriptions, a cross-Region finding aggregator, and custom insights. A single module call
turns on centralized security-posture management aligned with the Casey's (NPI / GLBA / FCA)
baseline. **Security Hub is enabled per account per Region.**

- **Module type:** Composite
- **Primary resource (keystone):** `aws_securityhub_account.this`

## In-scope resources

The module manages **all** of the following (allow-list):

- `aws_securityhub_account` — keystone (account/Region enablement)
- `aws_securityhub_standards_subscription` — subscribes standards by ARN (`map(object(...))`, `for_each`)
- `aws_securityhub_product_subscription` — third-party product integrations (`map(object(...))`, `for_each`)
- `aws_securityhub_finding_aggregator` — optional cross-Region finding aggregation
- `aws_securityhub_insight` — optional custom insights / saved finding queries (`map(object(...))`, `for_each`)

## Out-of-scope resources (consumed by reference)

Referenced by ARN, never created here:

- Finding sources (GuardDuty, Config, Inspector, Macie) — auto-integrate once enabled in the
  account; GuardDuty detector from `terraform-aws-guardduty`, Config recorder from `terraform-aws-config`
- SNS topics / EventBridge buses for finding routing — by `arn` (downstream of Security Hub)
- Member AWS accounts (org-wide) — referenced by account id (managed via delegated admin)

## Consumes

| Input | Type | Source module |
|---|---|---|
| (implicit) GuardDuty detector enabled | — | `terraform-aws-guardduty` |
| (implicit) Config recorder enabled | — | `terraform-aws-config` |
| `product_subscriptions[*].product_arn` | `string` (product ARN) | AWS/partner product catalog |

> Security Hub **ingests** findings from sibling security services rather than taking direct
> inputs from them; enabling GuardDuty/Config/Inspector in the account auto-feeds Security Hub.

## Required IAM permissions

Least-privilege actions the Terraform identity needs:

| Action | Required for |
|---|---|
| `securityhub:EnableSecurityHub`, `securityhub:DisableSecurityHub`, `securityhub:DescribeHub` | Account enablement |
| `securityhub:BatchEnableStandards`, `securityhub:BatchDisableStandards`, `securityhub:GetEnabledStandards` | Standards subscriptions |
| `securityhub:EnableImportFindingsForProduct`, `securityhub:DisableImportFindingsForProduct`, `securityhub:ListEnabledProductsForImport` | Product subscriptions |
| `securityhub:CreateFindingAggregator`, `securityhub:UpdateFindingAggregator`, `securityhub:DeleteFindingAggregator`, `securityhub:GetFindingAggregator` | Cross-Region aggregator |
| `securityhub:CreateInsight`, `securityhub:UpdateInsight`, `securityhub:DeleteInsight`, `securityhub:GetInsights` | Custom insights |
| `iam:CreateServiceLinkedRole` (for `securityhub.amazonaws.com`) | SLR auto-creation on enable |
| `securityhub:EnableOrganizationAdminAccount` | Org-wide delegated admin (optional) |

No `iam:PassRole` required by this module. No `securityhub:TagResource` /
`UntagResource` / `ListTagsForResource` required either — no Security Hub CSPM resource
managed here is taggable (see the tagging gotcha below).

## AWS Prerequisites

- **Service-linked role:** enabling Security Hub auto-creates the CSPM service-linked role via
  `iam:CreateServiceLinkedRole`. The classic CSPM service (the resources this module manages)
  uses `AWSServiceRoleForSecurityHub`; the newer *unified* Security Hub uses
  `AWSServiceRoleForSecurityHubV2`. See
  docs.aws.amazon.com/securityhub/latest/userguide/using-service-linked-roles.html.
- **Per-account, per-Region enablement:** Security Hub is enabled in each account and Region
  independently; `aws_securityhub_account` must exist before any standards/products/insights.
- **Standards are subscribed by ARN:** standards subscriptions reference standard ARNs (e.g.
  the AWS FSBP, CIS AWS Foundations, PCI DSS standard ARNs), which are Region-specific.
- **Cross-Region aggregator:** the finding aggregator is created in the designated **home
  Region**; linked Regions feed findings into it.
- **Organization-wide (optional):** multi-account Security Hub requires AWS Organizations and a
  **delegated administrator** (`securityhub:EnableOrganizationAdminAccount` from the management
  account).
- **Underlying recorders:** Config-backed controls require AWS Config resource recording to be
  enabled (wire `terraform-aws-config`); without it, those controls report `NO_DATA`. Security Hub
  generates *service-linked* AWS Config rules for its controls, and those rules do **not** count
  against the AWS Config managed-rule quota.
- **Quotas:** soft limits on custom insights and enabled standards per account.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Hub id (the account id where enabled) | references / audit |
| `arn` | Hub ARN (`arn:aws:securityhub:<region>:<acct>:hub/default`) — cross-resource reference type | governance / audit |
| `standards_subscription_arns` | Map of subscribed-standard ARNs | compliance reporting |
| `product_subscription_arns` | Map of product-subscription ARNs | integration audit |
| `finding_aggregator_id` | Cross-Region aggregator ID (when configured) | multi-Region views |
| `finding_aggregator_arn` | Cross-Region aggregator ARN (when configured) | multi-Region views |
| `insight_arns` | Map of custom-insight ARNs | dashboards |
| `tags_all` | Echo of `var.tags` only — see tagging gotcha below; **not** a real merged tag set | interface consistency |

## Provider gotchas

- **`aws_securityhub_account` is a singleton per account+Region** and is enablement, not a
  resource you scale — instantiate this module once per account+Region.
- **Standards subscriptions depend on the account being enabled first;** the module orders
  `account → standards / products / aggregator / insights`. Destroy reverses this.
- **`auto_enable_controls` / consolidated control findings** are account-level toggles on
  `aws_securityhub_account`; disabling Security Hub deletes findings.
- **Standard ARNs must be supplied in full** — the caller passes the complete `standards_arn`
  per entry; the module does **not** compose them from a slug. ARN formats are inconsistent
  across standards: FSBP, CIS v3.x, PCI v4, and NIST embed a Region
  (`arn:aws:securityhub:<region>::standards/...`), whereas older rulesets such as CIS v1.2.0
  are partition-global and Region-less (`arn:aws:securityhub:::ruleset/...`). A single
  slug+Region template would therefore produce wrong ARNs for some standards, so composition
  is the caller's responsibility (common ARNs are documented in the `standards` variable
  heredoc).
- **No Security Hub CSPM resource is taggable.** The `hashicorp/aws` provider exposes **no**
  `tags` argument on `aws_securityhub_account`, `_standards_subscription`,
  `_product_subscription`, `_finding_aggregator`, or `_insight`. (Only the separate, unified
  `aws_securityhub_account_v2` supports tags, and that is out of scope here.) `var.tags` is
  retained purely for interface consistency with the rest of the `terraform-aws-*` library and is
  **not applied to any resource**. The `tags_all` output is a plain echo of `var.tags`; it
  does **not** reflect a merged tag set and does **not** include provider `default_tags`,
  because there is no taggable resource to merge onto. Tag Security Hub-adjacent resources
  (the S3 finding-export bucket, the KMS key) in their own modules instead.
- **`arn` is the cross-resource reference type.**

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| Account enablement | enabled | disable (discouraged) |
| Standards | AWS FSBP **and** CIS AWS Foundations auto-subscribed via `enable_default_standards = true`; PCI DSS / NIST optional via the `standards` map (full ARN) | set `enable_default_standards = false` |
| Auto-enable new controls | `auto_enable_controls = true` (new controls turn on automatically) | `false` (drifts behind new AWS controls) |
| Consolidated findings | `control_finding_generator = SECURITY_CONTROL` | `STANDARD_CONTROL` (legacy) |
| Cross-Region aggregation | recommended for multi-Region accounts | single-Region (omit aggregator) |

## Design decisions

- One composite owns account enablement plus standards, products, the aggregator, and insights
  so a single call produces a complete security-posture baseline.
- Security Hub **ingests** from GuardDuty/Config/Inspector/Macie rather than configuring them;
  those are sibling modules (`terraform-aws-guardduty`, `terraform-aws-config`) and are deliberately
  out of scope here — Security Hub is the aggregation plane.
- Standards, products, the aggregator, and insights are all **optional** (`map(object(...))`
  defaulting `{}` / nullable) and rendered via `for_each` / `dynamic` blocks. The secure
  default subscribes the FSBP + CIS standards through `enable_default_standards = true` on the
  account keystone — **not** through explicit `aws_securityhub_standards_subscription`
  resources, which would conflict (duplicate-subscribe) with the auto-enabled pair. The
  `standards` map is therefore reserved for **additional** standards beyond FSBP + CIS.
