# A single account without Organizations: turn on a small AWS Config recorder and check the mandatory tags.
locals {
  project     = "acme"
  environment = "production"
  owner       = "platform@acme.example"
}

provider "aws" {
  region = "ap-south-1"

  default_tags {
    tags = {
      Project     = local.project
      Environment = local.environment
      Owner       = local.owner
      CostCentre  = "engineering"
      ManagedBy   = "terraform"
    }
  }
}

module "tag_policy" {
  source = "../.."
  # After publishing: source = "github.com/Cover-Ops/terraform-aws-tag-policy?ref=v0.1.0"

  project                = local.project
  environment            = local.environment
  owner                  = local.owner
  create_config_recorder = true
}
