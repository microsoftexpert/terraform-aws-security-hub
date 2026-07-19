###############################################################################
# tf_mod_aws_security_hub — main
#
# Keystone: aws_securityhub_account.this (the singleton per account+Region
# enablement). Every child resource references the account by depending on it,
# which establishes create/destroy ordering: account -> standards / products /
# aggregator / insights. Destroy reverses this.
#
# No resource here is taggable (the AWS provider does not expose `tags` on any
# Security Hub CSPM resource), so var.tags is intentionally not wired anywhere.
###############################################################################

# --- Account enablement (keystone) -----------------------------------------

resource "aws_securityhub_account" "this" {
 enable_default_standards = var.enable_default_standards
 auto_enable_controls = var.auto_enable_controls
 control_finding_generator = var.control_finding_generator
}

# --- Standards subscriptions (additional standards) ------------------------

resource "aws_securityhub_standards_subscription" "this" {
 for_each = var.standards

 standards_arn = each.value.standards_arn

 dynamic "timeouts" {
 for_each = (try(var.timeouts.create, null) != null || try(var.timeouts.delete, null) != null) ? [var.timeouts]: []
 content {
 create = try(timeouts.value.create, null)
 delete = try(timeouts.value.delete, null)
 }
 }

 # Standards can only be subscribed once the hub is enabled.
 depends_on = [aws_securityhub_account.this]
}

# --- Product subscriptions (third-party integrations) ----------------------

resource "aws_securityhub_product_subscription" "this" {
 for_each = var.product_subscriptions

 product_arn = each.value.product_arn

 depends_on = [aws_securityhub_account.this]
}

# --- Cross-Region finding aggregator (optional) ----------------------------

resource "aws_securityhub_finding_aggregator" "this" {
 for_each = var.finding_aggregator != null ? { this = var.finding_aggregator }: {}

 linking_mode = each.value.linking_mode
 specified_regions = each.value.linking_mode == "ALL_REGIONS" ? null: each.value.specified_regions

 depends_on = [aws_securityhub_account.this]
}

# --- Custom insights (saved finding queries) -------------------------------

resource "aws_securityhub_insight" "this" {
 for_each = var.insights

 name = each.key
 group_by_attribute = each.value.group_by_attribute

 filters {
 # --- String filters ---
 dynamic "aws_account_id" {
 for_each = coalesce(each.value.filters.aws_account_id, [])
 content {
 comparison = aws_account_id.value.comparison
 value = aws_account_id.value.value
 }
 }
 dynamic "company_name" {
 for_each = coalesce(each.value.filters.company_name, [])
 content {
 comparison = company_name.value.comparison
 value = company_name.value.value
 }
 }
 dynamic "product_name" {
 for_each = coalesce(each.value.filters.product_name, [])
 content {
 comparison = product_name.value.comparison
 value = product_name.value.value
 }
 }
 dynamic "generator_id" {
 for_each = coalesce(each.value.filters.generator_id, [])
 content {
 comparison = generator_id.value.comparison
 value = generator_id.value.value
 }
 }
 dynamic "type" {
 for_each = coalesce(each.value.filters.type, [])
 content {
 comparison = type.value.comparison
 value = type.value.value
 }
 }
 dynamic "title" {
 for_each = coalesce(each.value.filters.title, [])
 content {
 comparison = title.value.comparison
 value = title.value.value
 }
 }
 dynamic "description" {
 for_each = coalesce(each.value.filters.description, [])
 content {
 comparison = description.value.comparison
 value = description.value.value
 }
 }
 dynamic "resource_type" {
 for_each = coalesce(each.value.filters.resource_type, [])
 content {
 comparison = resource_type.value.comparison
 value = resource_type.value.value
 }
 }
 dynamic "resource_id" {
 for_each = coalesce(each.value.filters.resource_id, [])
 content {
 comparison = resource_id.value.comparison
 value = resource_id.value.value
 }
 }
 dynamic "resource_region" {
 for_each = coalesce(each.value.filters.resource_region, [])
 content {
 comparison = resource_region.value.comparison
 value = resource_region.value.value
 }
 }
 dynamic "severity_label" {
 for_each = coalesce(each.value.filters.severity_label, [])
 content {
 comparison = severity_label.value.comparison
 value = severity_label.value.value
 }
 }
 dynamic "compliance_status" {
 for_each = coalesce(each.value.filters.compliance_status, [])
 content {
 comparison = compliance_status.value.comparison
 value = compliance_status.value.value
 }
 }
 dynamic "record_state" {
 for_each = coalesce(each.value.filters.record_state, [])
 content {
 comparison = record_state.value.comparison
 value = record_state.value.value
 }
 }
 dynamic "workflow_status" {
 for_each = coalesce(each.value.filters.workflow_status, [])
 content {
 comparison = workflow_status.value.comparison
 value = workflow_status.value.value
 }
 }

 # --- Number filters ---
 dynamic "confidence" {
 for_each = coalesce(each.value.filters.confidence, [])
 content {
 eq = try(confidence.value.eq, null)
 gte = try(confidence.value.gte, null)
 lte = try(confidence.value.lte, null)
 }
 }
 dynamic "criticality" {
 for_each = coalesce(each.value.filters.criticality, [])
 content {
 eq = try(criticality.value.eq, null)
 gte = try(criticality.value.gte, null)
 lte = try(criticality.value.lte, null)
 }
 }

 # --- Date filters ---
 dynamic "created_at" {
 for_each = coalesce(each.value.filters.created_at, [])
 content {
 start = try(created_at.value.start, null)
 end = try(created_at.value.end, null)
 dynamic "date_range" {
 for_each = try(created_at.value.date_range, null) != null ? [created_at.value.date_range]: []
 content {
 unit = date_range.value.unit
 value = date_range.value.value
 }
 }
 }
 }
 dynamic "updated_at" {
 for_each = coalesce(each.value.filters.updated_at, [])
 content {
 start = try(updated_at.value.start, null)
 end = try(updated_at.value.end, null)
 dynamic "date_range" {
 for_each = try(updated_at.value.date_range, null) != null ? [updated_at.value.date_range]: []
 content {
 unit = date_range.value.unit
 value = date_range.value.value
 }
 }
 }
 }
 dynamic "first_observed_at" {
 for_each = coalesce(each.value.filters.first_observed_at, [])
 content {
 start = try(first_observed_at.value.start, null)
 end = try(first_observed_at.value.end, null)
 dynamic "date_range" {
 for_each = try(first_observed_at.value.date_range, null) != null ? [first_observed_at.value.date_range]: []
 content {
 unit = date_range.value.unit
 value = date_range.value.value
 }
 }
 }
 }
 dynamic "last_observed_at" {
 for_each = coalesce(each.value.filters.last_observed_at, [])
 content {
 start = try(last_observed_at.value.start, null)
 end = try(last_observed_at.value.end, null)
 dynamic "date_range" {
 for_each = try(last_observed_at.value.date_range, null) != null ? [last_observed_at.value.date_range]: []
 content {
 unit = date_range.value.unit
 value = date_range.value.value
 }
 }
 }
 }

 # --- Map filters ---
 dynamic "resource_tags" {
 for_each = coalesce(each.value.filters.resource_tags, [])
 content {
 comparison = resource_tags.value.comparison
 key = resource_tags.value.key
 value = resource_tags.value.value
 }
 }
 dynamic "product_fields" {
 for_each = coalesce(each.value.filters.product_fields, [])
 content {
 comparison = product_fields.value.comparison
 key = product_fields.value.key
 value = product_fields.value.value
 }
 }
 dynamic "user_defined_values" {
 for_each = coalesce(each.value.filters.user_defined_values, [])
 content {
 comparison = user_defined_values.value.comparison
 key = user_defined_values.value.key
 value = user_defined_values.value.value
 }
 }

 # --- IP filters ---
 dynamic "network_source_ipv4" {
 for_each = coalesce(each.value.filters.network_source_ipv4, [])
 content {
 cidr = network_source_ipv4.value.cidr
 }
 }
 dynamic "network_destination_ipv4" {
 for_each = coalesce(each.value.filters.network_destination_ipv4, [])
 content {
 cidr = network_destination_ipv4.value.cidr
 }
 }

 # --- Keyword filter ---
 dynamic "keyword" {
 for_each = coalesce(each.value.filters.keyword, [])
 content {
 value = keyword.value.value
 }
 }
 }

 depends_on = [aws_securityhub_account.this]
}
