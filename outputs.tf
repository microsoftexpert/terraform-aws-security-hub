###############################################################################
# tf_mod_aws_security_hub — outputs
#
# Primary outputs are id + arn (the cross-resource reference types). The child
# collections are emitted as maps keyed by the same stable keys used on input
# for easy cross-referencing. No Security Hub CSPM resource is taggable, so the
# tags_all output echoes var.tags only (see its description).
###############################################################################

# --- Account enablement (keystone) -----------------------------------------

output "id" {
 description = "The Security Hub hub ID — the AWS account ID in which Security Hub is enabled for this Region."
 value = aws_securityhub_account.this.id
}

output "arn" {
 description = "ARN of the Security Hub hub (cross-resource reference type). Format: arn:<partition>:securityhub:<region>:<account-id>:hub/default."
 value = aws_securityhub_account.this.arn
}

# --- Standards subscriptions ------------------------------------------------

output "standards_subscription_arns" {
 description = "Map of standards label => standards-subscription ARN for every additional standard subscribed via var.standards. (AWS FSBP + CIS, when auto-enabled via enable_default_standards, are not represented here.)"
 value = { for k, v in aws_securityhub_standards_subscription.this: k => v.arn }
}

# --- Product subscriptions --------------------------------------------------

output "product_subscription_arns" {
 description = "Map of product label => product-subscription ARN for every aws_securityhub_product_subscription managed by this module."
 value = { for k, v in aws_securityhub_product_subscription.this: k => v.arn }
}

# --- Finding aggregator -----------------------------------------------------

output "finding_aggregator_id" {
 description = "ID of the cross-Region finding aggregator, or null when no aggregator is configured."
 value = try(aws_securityhub_finding_aggregator.this["this"].id, null)
}

output "finding_aggregator_arn" {
 description = "ARN of the cross-Region finding aggregator, or null when no aggregator is configured."
 value = try(aws_securityhub_finding_aggregator.this["this"].arn, null)
}

# --- Custom insights --------------------------------------------------------

output "insight_arns" {
 description = "Map of insight name => insight ARN for every aws_securityhub_insight managed by this module."
 value = { for k, v in aws_securityhub_insight.this: k => v.arn }
}

# --- Tags (interface consistency only) -------------------------------------

output "tags_all" {
 description = <<EOT
Echo of var.tags. Provided for interface consistency with the rest of the
tf_mod_aws_* library. No Security Hub CSPM resource supports tagging in the
hashicorp/aws provider, so this does NOT reflect a real resource's merged
tag set and does NOT include provider default_tags — there is no taggable
resource in this module to merge onto.
EOT
 value = var.tags
}
