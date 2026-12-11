output "tags" {
  description = "The mandatory tags. Pass them to your provider's default_tags so everything you build carries them."
  value       = local.tags
}

output "config_rule_name" {
  description = "The Config rule. AWS Config → Rules → this name lists the non-compliant resources."
  value       = aws_config_config_rule.required_tags.name
}

output "tag_policy_id" {
  description = "The Organizations tag policy (null without use_organizations)."
  value       = var.use_organizations ? aws_organizations_policy.tags[0].id : null
}

output "tag_policy_json" {
  description = "The tag policy content, also useful to paste into the Organizations console."
  value       = jsonencode(local.tag_policy)
}
