###############################################################################
# tf_mod_aws_security_hub — variables
#
# Composite module for AWS Security Hub (CSPM). The keystone is the singleton
# account enablement (aws_securityhub_account.this). Child collections are
# for_each maps: standards subscriptions, product subscriptions, and custom
# insights. The cross-Region finding aggregator is an optional single object.
#
# Secure-by-default: Security Hub is enabled, the AWS-designated default
# standards (AWS FSBP + CIS AWS Foundations) are auto-subscribed via
# enable_default_standards, new controls auto-enable, and findings are
# consolidated (one finding per control across standards).
#
# TAGGING NOTE: no Security Hub CSPM resource in the hashicorp/aws provider
# (account, standards/product subscription, finding aggregator, or insight)
# supports a `tags` argument. var.tags is therefore retained for interface
# consistency with the rest of the tf_mod_aws_* library and for forward
# compatibility, but it is not applied to any resource by this module. See the
# tags variable and the tags_all output for the full caveat.
###############################################################################

# --- Account enablement (keystone) -----------------------------------------

variable "enable_default_standards" {
 description = <<EOT
Whether to enable the security standards that Security Hub designates as
automatically enabled — currently AWS Foundational Security Best Practices
(FSBP) and CIS AWS Foundations Benchmark.

Defaults to true (secure baseline — turn on the AWS-recommended posture
checks the moment the hub is enabled). Leaving this true is how the module
delivers the FSBP + CIS baseline; the `standards` variable is for ADDITIONAL
standards (PCI DSS, NIST, etc.) beyond these two. Set false only with a
documented exception, e.g. when standards are managed centrally by a delegated
administrator account.
EOT
 type = bool
 default = true
}

variable "auto_enable_controls" {
 description = <<EOT
Whether to automatically enable new controls as they are added to standards
that are already enabled.

Defaults to true (secure baseline — stay current with new AWS controls
automatically). Setting false freezes the enabled-control set and causes the
account to drift behind newly published AWS controls, which must then be enabled
by hand. For organization member accounts, this can only be set in the
administrator account.
EOT
 type = bool
 default = true
}

variable "control_finding_generator" {
 description = <<EOT
How Security Hub generates control findings across standards.

 SECURITY_CONTROL - (default) consolidated control findings: a single finding
 per control check even when the control applies to
 multiple enabled standards. Recommended and the default — fewer duplicate findings to triage.
 STANDARD_CONTROL - legacy behavior: a separate finding per standard the
 control applies to (more, duplicated findings).

For accounts that are part of an organization, this value can only be updated in
the administrator account.
EOT
 type = string
 default = "SECURITY_CONTROL"

 validation {
 condition = contains(["SECURITY_CONTROL", "STANDARD_CONTROL"], var.control_finding_generator)
 error_message = "control_finding_generator must be one of: SECURITY_CONTROL, STANDARD_CONTROL."
 }
}

# --- Standards subscriptions (additional standards) ------------------------

variable "standards" {
 description = <<EOT
Map of ADDITIONAL Security Hub standards to subscribe, keyed by a stable label
(the map key is only an identifier; the subscription is driven by standards_arn).
Each entry is one aws_securityhub_standards_subscription.

 standards = {
 "pci-dss-v4" = {
 standards_arn = "arn:aws:securityhub:us-east-1::standards/pci-dss/v/4.0.1"
 }
 "nist-800-53-rev5" = {
 standards_arn = "arn:aws:securityhub:us-east-1::standards/nist-800-53/v/5.0.0"
 }
 }

Do NOT list AWS FSBP or CIS AWS Foundations here when enable_default_standards
is true — they are already subscribed automatically and adding them again
conflicts. Use this map only for standards beyond the auto-enabled pair.

Standard ARNs are Region-specific for some standards and partition-global for
others, so the FULL ARN is required (the module does not compose it). Common
ARNs (substitute your Region/partition where the format embeds a Region):
 AWS FSBP arn:aws:securityhub:<region>::standards/aws-foundational-security-best-practices/v/1.0.0
 CIS AWS Foundations v3.0 arn:aws:securityhub:<region>::standards/cis-aws-foundations-benchmark/v/3.0.0
 CIS AWS Foundations v1.2 arn:aws:securityhub:::ruleset/cis-aws-foundations-benchmark/v/1.2.0
 PCI DSS v4.0.1 arn:aws:securityhub:<region>::standards/pci-dss/v/4.0.1
 NIST SP 800-53 Rev. 5 arn:aws:securityhub:<region>::standards/nist-800-53/v/5.0.0

Defaults to {} (only the auto-enabled FSBP + CIS standards are active).
Security Hub must be enabled before any standard is subscribed; the module
orders account -> standards automatically.
EOT
 type = map(object({
 standards_arn = string
 }))
 default = {}

 validation {
 condition = alltrue([for s in values(var.standards): can(regex("^arn:aws", s.standards_arn))])
 error_message = "Each standards entry must supply a full standards_arn beginning with 'arn:aws'."
 }
}

# --- Product subscriptions (third-party integrations) ----------------------

variable "product_subscriptions" {
 description = <<EOT
Map of third-party product integrations to enable for finding import, keyed by a
stable label. Each entry is one aws_securityhub_product_subscription and accepts
findings from the named partner/AWS product into this hub.

 product_subscriptions = {
 "inspector" = {
 product_arn = "arn:aws:securityhub:us-east-1::product/aws/inspector"
 }
 "partner-xyz" = {
 product_arn = "arn:aws:securityhub:us-east-1:123456789012:product/partner/solution"
 }
 }

product_arn is the Region-specific ARN from the Security Hub product catalog
(`aws securityhub describe-products`). AWS-native sources (GuardDuty, Inspector,
Macie, Config, IAM Access Analyzer) auto-integrate once enabled in the account
and usually do NOT need an explicit subscription — use this map mainly for
partner products. Defaults to {} (no explicit product subscriptions).
EOT
 type = map(object({
 product_arn = string
 }))
 default = {}

 validation {
 condition = alltrue([for p in values(var.product_subscriptions): can(regex("^arn:aws", p.product_arn))])
 error_message = "Each product_subscriptions entry must supply a full product_arn beginning with 'arn:aws'."
 }
}

# --- Cross-Region finding aggregator (optional) ----------------------------

variable "finding_aggregator" {
 description = <<EOT
Optional cross-Region finding aggregator (aws_securityhub_finding_aggregator).
Create this in the designated HOME Region; linked Regions feed their findings
into it for a single-pane multi-Region view. Exactly one aggregator is supported
per account.

 finding_aggregator = {
 linking_mode = "ALL_REGIONS" # ALL_REGIONS | ALL_REGIONS_EXCEPT_SPECIFIED | SPECIFIED_REGIONS
 specified_regions = [] # required for the EXCEPT / SPECIFIED modes; omit/empty for ALL_REGIONS
 }

linking_mode:
 ALL_REGIONS - aggregate every Region, including new Regions you opt into later.
 ALL_REGIONS_EXCEPT_SPECIFIED - aggregate all Regions EXCEPT those in specified_regions.
 SPECIFIED_REGIONS - aggregate ONLY the Regions in specified_regions.

Defaults to null (no aggregator — single-Region operation). Recommended for any
account operating in more than one Region so findings are not siloed per Region.
EOT
 type = object({
 linking_mode = string
 specified_regions = optional(set(string), [])
 })
 default = null

 validation {
 condition = var.finding_aggregator == null ? true: contains(["ALL_REGIONS", "ALL_REGIONS_EXCEPT_SPECIFIED", "SPECIFIED_REGIONS"], var.finding_aggregator.linking_mode)
 error_message = "finding_aggregator.linking_mode must be one of: ALL_REGIONS, ALL_REGIONS_EXCEPT_SPECIFIED, SPECIFIED_REGIONS."
 }

 validation {
 condition = var.finding_aggregator == null ? true: (var.finding_aggregator.linking_mode == "ALL_REGIONS" || length(var.finding_aggregator.specified_regions) > 0)
 error_message = "finding_aggregator.specified_regions is required (non-empty) when linking_mode is ALL_REGIONS_EXCEPT_SPECIFIED or SPECIFIED_REGIONS."
 }
}

# --- Custom insights (saved finding queries) -------------------------------

variable "insights" {
 description = <<EOT
Map of custom Security Hub insights keyed by a stable label (the map key is used
as the insight `name`). Each insight is one aws_securityhub_insight — a saved,
grouped query over findings.

 insights = {
 "active-critical-by-account" = {
 group_by_attribute = "AwsAccountId"
 filters = {
 severity_label = [{ comparison = "EQUALS", value = "CRITICAL" }]
 record_state = [{ comparison = "EQUALS", value = "ACTIVE" }]
 }
 }
 "failed-controls-by-resource" = {
 group_by_attribute = "ResourceType"
 filters = {
 compliance_status = [{ comparison = "EQUALS", value = "FAILED" }]
 workflow_status = [{ comparison = "EQUALS", value = "NEW" }]
 }
 }
 }

group_by_attribute (Required) is the field the insight groups results by, e.g.
AwsAccountId, ResourceType, SeverityLabel, ComplianceStatus, ResourceId.

filters (Required) must contain at least one dimension. The schema below is a
curated subset of the most useful of the provider's ~93 insight filter fields,
grouped by filter category. Each category has a fixed shape:
 String filter list(object({ comparison, value }))
 comparison: EQUALS | NOT_EQUALS | PREFIX | PREFIX_NOT_EQUALS | CONTAINS | NOT_CONTAINS
 Number filter list(object({ eq, gte, lte })) (provide exactly one per entry)
 Date filter list(object({ start, end, date_range = { unit = "DAYS", value = N } }))
 use either an absolute start/end OR a relative date_range, not both
 Map filter list(object({ comparison, key, value })) comparison: EQUALS | NOT_EQUALS
 IP filter list(object({ cidr }))
 Keyword filter list(object({ value }))

Defaults to {} (no custom insights — Security Hub's built-in managed insights
still apply). tags are not supported on insights by the AWS provider.
EOT
 type = map(object({
 group_by_attribute = string
 filters = object({
 # --- String filters ---
 aws_account_id = optional(list(object({ comparison = string, value = string })))
 company_name = optional(list(object({ comparison = string, value = string })))
 product_name = optional(list(object({ comparison = string, value = string })))
 generator_id = optional(list(object({ comparison = string, value = string })))
 type = optional(list(object({ comparison = string, value = string })))
 title = optional(list(object({ comparison = string, value = string })))
 description = optional(list(object({ comparison = string, value = string })))
 resource_type = optional(list(object({ comparison = string, value = string })))
 resource_id = optional(list(object({ comparison = string, value = string })))
 resource_region = optional(list(object({ comparison = string, value = string })))
 severity_label = optional(list(object({ comparison = string, value = string })))
 compliance_status = optional(list(object({ comparison = string, value = string })))
 record_state = optional(list(object({ comparison = string, value = string })))
 workflow_status = optional(list(object({ comparison = string, value = string })))

 # --- Number filters ---
 confidence = optional(list(object({ eq = optional(string), gte = optional(string), lte = optional(string) })))
 criticality = optional(list(object({ eq = optional(string), gte = optional(string), lte = optional(string) })))

 # --- Date filters ---
 created_at = optional(list(object({ start = optional(string), end = optional(string), date_range = optional(object({ unit = string, value = number })) })))
 updated_at = optional(list(object({ start = optional(string), end = optional(string), date_range = optional(object({ unit = string, value = number })) })))
 first_observed_at = optional(list(object({ start = optional(string), end = optional(string), date_range = optional(object({ unit = string, value = number })) })))
 last_observed_at = optional(list(object({ start = optional(string), end = optional(string), date_range = optional(object({ unit = string, value = number })) })))

 # --- Map filters ---
 resource_tags = optional(list(object({ comparison = string, key = string, value = string })))
 product_fields = optional(list(object({ comparison = string, key = string, value = string })))
 user_defined_values = optional(list(object({ comparison = string, key = string, value = string })))

 # --- IP filters ---
 network_source_ipv4 = optional(list(object({ cidr = string })))
 network_destination_ipv4 = optional(list(object({ cidr = string })))

 # --- Keyword filter ---
 keyword = optional(list(object({ value = string })))
 })
 }))
 default = {}

 validation {
 condition = alltrue([for i in values(var.insights): length(i.group_by_attribute) > 0])
 error_message = "Each insight must specify a non-empty group_by_attribute."
 }
}

# --- Universal tail: tags, then timeouts -----------------------------------

variable "tags" {
 description = <<EOT
A map of tags retained for interface consistency with the rest of the
tf_mod_aws_* library and for forward compatibility.

IMPORTANT: No Security Hub CSPM resource exposed by the hashicorp/aws provider
(aws_securityhub_account, _standards_subscription, _product_subscription,
_finding_aggregator, or _insight) accepts a `tags` argument. This value is
therefore NOT applied to any resource created by this module. It is surfaced
back through the tags_all output so callers have a stable interface, but it does
not merge with provider default_tags on any resource (there is no taggable
resource to merge onto). Tag Security Hub-adjacent resources (e.g. the S3
finding-export bucket or the KMS key) in their own modules instead.
EOT
 type = map(string)
 default = {}
}

variable "timeouts" {
 description = <<EOT
Optional Terraform operation timeouts. These apply to STANDARDS SUBSCRIPTION
operations (the only sub-resource in this module that exposes timeouts);
subscribing/unsubscribing a standard can take several minutes. The account,
product subscriptions, finding aggregator, and insights have no configurable
timeouts.
EOT
 type = object({
 create = optional(string)
 delete = optional(string)
 })
 default = {}
}
