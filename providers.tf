terraform {
 required_version = ">= 1.12.0"

 required_providers {
 aws = {
 source = "hashicorp/aws"
 version = ">= 6.0, < 7.0"
 }
 }
}

# No provider "aws" {} block is declared inside this module.
#
# Security Hub (CSPM) is a regional, per-account service: the account
# enablement (aws_securityhub_account.this) and every child resource
# (standards subscriptions, product subscriptions, the finding aggregator, and
# custom insights) are created in the Region of the inherited provider. The
# caller configures region, credentials, default_tags, and assume_role at the
# root module / pipeline level and this module inherits that provider.
#
# Security Hub is enabled exactly ONCE per account per Region. To manage
# Security Hub in multiple Regions, instantiate this module once per Region
# using provider aliases passed via `providers = { aws = aws.<region_alias> }`.
# The cross-Region finding aggregator is created in the designated home Region
# and pulls findings from the linked Regions.
