variable "project" {
  description = "Short name of the product or company, used in names and the Project tag (lowercase, digits, hyphens)."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.project))
    error_message = "Use 2-31 characters: lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Which environment this is: production, staging or development."
  type        = string
  validation {
    condition     = contains(["production", "staging", "development"], var.environment)
    error_message = "Use production, staging or development."
  }
}

variable "owner" {
  description = "Who answers for spend on what this kit manages: a team or a person's email. Goes in the Owner tag."
  type        = string
}

variable "cost_centre" {
  description = "Cost centre or budget line for the CostCentre tag, e.g. engineering."
  type        = string
  default     = "engineering"
}

variable "required_tags" {
  description = "Tag keys every resource must carry (at most 6, the limit of the Config rule)."
  type        = list(string)
  default     = ["Project", "Environment", "Owner", "CostCentre", "ManagedBy"]
  validation {
    condition     = length(var.required_tags) >= 1 && length(var.required_tags) <= 6
    error_message = "Give 1 to 6 tag keys."
  }
}

variable "allowed_values" {
  description = "Allowed values per tag key, written into the tag policy (Organizations only)."
  type        = map(list(string))
  default     = { Environment = ["production", "staging", "development"] }
}

variable "checked_resource_types" {
  description = "Resource types the Config rule checks, e.g. [\"AWS::EC2::Instance\"]. [] checks every type REQUIRED_TAGS supports that Config records."
  type        = list(string)
  default     = []
}

variable "use_organizations" {
  description = "Also create an AWS Organizations tag policy. Apply from the management account (or a delegated administrator) with tag policies enabled."
  type        = bool
  default     = false
}

variable "organization_target_ids" {
  description = "Where to attach the tag policy: the root (r-...), OUs (ou-...) or account IDs. Used only with use_organizations = true."
  type        = list(string)
  default     = []
}

variable "enforce_for" {
  description = "Resource types for which the tag policy BLOCKS tagging that breaks it, e.g. [\"ec2:instance\"]. [] reports only."
  type        = list(string)
  default     = []
}

variable "create_config_recorder" {
  description = "Create an AWS Config recorder, S3 bucket and delivery channel. Leave false if Config is already on in this region (one recorder per region)."
  type        = bool
  default     = false
}

variable "recorded_resource_types" {
  description = "Resource types the new recorder records (only with create_config_recorder = true). Fewer types cost less."
  type        = list(string)
  default     = ["AWS::EC2::Instance", "AWS::EC2::Volume", "AWS::RDS::DBInstance", "AWS::S3::Bucket", "AWS::Lambda::Function", "AWS::ECS::Service", "AWS::EKS::Cluster", "AWS::DynamoDB::Table", "AWS::ElasticLoadBalancingV2::LoadBalancer"]
}

variable "extra_tags" {
  description = "More tags to add to everything this kit creates."
  type        = map(string)
  default     = {}
}

variable "config_bucket_force_destroy" {
  description = "Let `terraform destroy` delete the AWS Config bucket with the configuration history in it. Keep false in a real account; true only for a short-lived test."
  type        = bool
  default     = false
}
