# CoverOps Marketplace kit: mandatory tags, checked.
# An AWS Config rule (REQUIRED_TAGS) lists every resource missing one of the mandatory tags, in any
# account. With use_organizations = true it also adds an AWS Organizations tag policy that fixes the
# tags' spelling and allowed Environment values across accounts. Report only by default: the tag
# policy blocks non-compliant tagging only for the resource types you list in enforce_for. Apache 2.0.

data "aws_caller_identity" "this" {}
data "aws_partition" "this" {}

locals {
  tags = merge(var.extra_tags, {
    Project     = var.project
    Environment = var.environment
    Owner       = var.owner
    CostCentre  = var.cost_centre
    ManagedBy   = "terraform"
    Kit         = "coverops/aws-tag-policy"
  })
  name = "${var.project}-${var.environment}-tag-policy"

  # REQUIRED_TAGS takes up to six keys: tag1Key ... tag6Key.
  required = { for i, k in var.required_tags : "tag${i + 1}Key" => k }

  # Tag policy: the exact key spelling, allowed values where given, enforcement where asked.
  tag_policy = {
    tags = { for k in var.required_tags : lower(k) => merge(
      { tag_key = { "@@assign" = k } },
      contains(keys(var.allowed_values), k) ? { tag_value = { "@@assign" = var.allowed_values[k] } } : {},
      length(var.enforce_for) > 0 ? { enforced_for = { "@@assign" = var.enforce_for } } : {},
    ) }
  }
}

# --- AWS Organizations tag policy (management account only) -------------------------

resource "aws_organizations_policy" "tags" {
  count       = var.use_organizations ? 1 : 0
  name        = local.name
  description = "Mandatory tags (CoverOps kit aws-tag-policy)"
  type        = "TAG_POLICY"
  content     = jsonencode(local.tag_policy)
  tags        = local.tags
}

resource "aws_organizations_policy_attachment" "tags" {
  for_each  = var.use_organizations ? toset(var.organization_target_ids) : toset([])
  policy_id = aws_organizations_policy.tags[0].id
  target_id = each.value
}

# --- AWS Config recorder (optional: most accounts with Config already have one) ----------

resource "aws_s3_bucket" "config" {
  count         = var.create_config_recorder ? 1 : 0
  bucket        = "${var.project}-config-${data.aws_caller_identity.this.account_id}"
  force_destroy = var.config_bucket_force_destroy
  tags          = local.tags
}

resource "aws_s3_bucket_public_access_block" "config" {
  count                   = var.create_config_recorder ? 1 : 0
  bucket                  = aws_s3_bucket.config[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "config" {
  count  = var.create_config_recorder ? 1 : 0
  bucket = aws_s3_bucket.config[0].id
  rule {
    id     = "expire-config-history"
    status = "Enabled"
    filter {}
    expiration {
      days = 365
    }
  }
}

data "aws_iam_policy_document" "config_bucket" {
  count = var.create_config_recorder ? 1 : 0
  statement {
    sid       = "ConfigAclCheck"
    actions   = ["s3:GetBucketAcl", "s3:ListBucket"]
    resources = [aws_s3_bucket.config[0].arn]
    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "AWS:SourceAccount"
      values   = [data.aws_caller_identity.this.account_id]
    }
  }
  statement {
    sid       = "ConfigWrite"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.config[0].arn}/AWSLogs/${data.aws_caller_identity.this.account_id}/Config/*"]
    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }
    condition {
      test     = "StringEquals"
      variable = "AWS:SourceAccount"
      values   = [data.aws_caller_identity.this.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "config" {
  count  = var.create_config_recorder ? 1 : 0
  bucket = aws_s3_bucket.config[0].id
  policy = data.aws_iam_policy_document.config_bucket[0].json
}

data "aws_iam_policy_document" "config_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "config" {
  count              = var.create_config_recorder ? 1 : 0
  name               = "${local.name}-config"
  assume_role_policy = data.aws_iam_policy_document.config_trust.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "config" {
  count      = var.create_config_recorder ? 1 : 0
  role       = aws_iam_role.config[0].name
  policy_arn = "arn:${data.aws_partition.this.partition}:iam::aws:policy/service-role/AWS_ConfigRole"
}

resource "aws_config_configuration_recorder" "this" {
  count    = var.create_config_recorder ? 1 : 0
  name     = local.name
  role_arn = aws_iam_role.config[0].arn

  # Only these resource types are recorded: recording everything costs more.
  recording_group {
    all_supported  = false
    resource_types = var.recorded_resource_types
    recording_strategy {
      use_only = "INCLUSION_BY_RESOURCE_TYPES"
    }
  }
}

resource "aws_config_delivery_channel" "this" {
  count          = var.create_config_recorder ? 1 : 0
  name           = local.name
  s3_bucket_name = aws_s3_bucket.config[0].id

  depends_on = [aws_config_configuration_recorder.this, aws_s3_bucket_policy.config]
}

resource "aws_config_configuration_recorder_status" "this" {
  count      = var.create_config_recorder ? 1 : 0
  name       = aws_config_configuration_recorder.this[0].name
  is_enabled = true

  depends_on = [aws_config_delivery_channel.this]
}

# --- The check ------------------------------------------------------------------------

resource "aws_config_config_rule" "required_tags" {
  name             = "${local.name}-required-tags"
  description      = "Resources must carry: ${join(", ", var.required_tags)} (CoverOps kit aws-tag-policy)"
  input_parameters = jsonencode(local.required)

  source {
    owner             = "AWS"
    source_identifier = "REQUIRED_TAGS"
  }

  dynamic "scope" {
    for_each = length(var.checked_resource_types) > 0 ? [1] : []
    content {
      compliance_resource_types = var.checked_resource_types
    }
  }

  tags       = local.tags
  depends_on = [aws_config_configuration_recorder_status.this]
}
