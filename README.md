# Mandatory tags: tag policy and Config check

A CoverOps Marketplace kit. Cost reports are only as good as the tags: one untagged instance is spend nobody owns. This kit adds an **AWS Config rule (`REQUIRED_TAGS`)** that lists every resource missing one of the mandatory tags (`Project`, `Environment`, `Owner`, `CostCentre`, `ManagedBy`), in any account. With AWS Organizations it also adds a **tag policy** that fixes the tags' spelling and the allowed `Environment` values across all accounts. It reports by default; blocking is an explicit switch. Terraform ≥ 1.6 or OpenTofu ≥ 1.6, AWS provider 6.x. Apache 2.0.

> Status: **v0.1.0, tested on 2026-12-11**: applied, re-planned with no changes and destroyed on a sandbox AWS account (ap-south-1), nothing left behind. Run `terraform plan` before you apply it to your account.

## What it creates

| Resource | Why | Cost |
|---|---|---|
| AWS Config rule `REQUIRED_TAGS` | Lists resources missing a mandatory tag, as they are created or changed | US$0.001 per evaluation |
| Organizations tag policy + attachments (only with `use_organizations = true`) | One spelling of each tag and allowed values across accounts; blocks only for `enforce_for` types | Free |
| AWS Config recorder, delivery channel, private S3 bucket (365-day expiry) and IAM role (only with `create_config_recorder = true`) | Config must record resources before a rule can check them | US$0.003 per configuration item recorded |

**Estimated monthly cost: about ₹100–₹500** (estimate, at AWS list prices: a startup account with a few hundred resources records about 1,000 configuration items and a few thousand evaluations a month). With an existing Config recorder only the evaluations are added.

## Mandatory tags
Everything the kit creates carries `Project`, `Environment`, `Owner`, `CostCentre`, `ManagedBy` and `Kit`.

## Before you apply
- **Is AWS Config already on in this region?** AWS Config → Settings. If yes, keep `create_config_recorder = false` (only one recorder per region is allowed). If no, set it to `true`; the recorder records only `recorded_resource_types`, which keeps the cost down.
- **With Organizations:** apply from the management account (or a delegated administrator), enable tag policies first (Organizations → Policies → Tag policies → Enable), and list the root, OUs or accounts in `organization_target_ids`.
- Start with `enforce_for = []`. Enforcement makes AWS **refuse** tagging calls that break the policy (for example `Environment=prod`), which can break deploys. Fix what the reports show, then enforce type by type.
- Tag policies do not stop resources being created without tags; the Config rule is what finds those.

## Use

```hcl
module "tag_policy" {
  source = "github.com/Cover-Ops/terraform-aws-tag-policy?ref=v0.1.0"

  project                = "acme"
  environment            = "production"
  owner                  = "platform@acme.example"
  create_config_recorder = true # false if AWS Config is already on
}
```

Full example: [`examples/basic`](examples/basic).

## Inputs

| Name | Description | Default |
|---|---|---|
| `project` | Short name of the product or company, used in names and the Project tag (lowercase, digits, hyphens). | required |
| `environment` | Which environment this is: production, staging or development. | required |
| `owner` | Who answers for spend on what this kit manages: a team or a person's email. Goes in the Owner tag. | required |
| `cost_centre` | Cost centre or budget line for the CostCentre tag, e.g. engineering. | `engineering` |
| `required_tags` | Tag keys every resource must carry (at most 6, the limit of the Config rule). | `["Project", "Environment", "Owner", "CostCentre", "ManagedBy"]` |
| `allowed_values` | Allowed values per tag key, written into the tag policy (Organizations only). | `{ Environment = ["production", "staging", "development"] }` |
| `checked_resource_types` | Resource types the Config rule checks, e.g. ["AWS::EC2::Instance"]. [] checks every type REQUIRED_TAGS supports that Config records. | `[]` |
| `use_organizations` | Also create an AWS Organizations tag policy. Apply from the management account (or a delegated administrator) with tag policies enabled. | `false` |
| `organization_target_ids` | Where to attach the tag policy: the root (r-...), OUs (ou-...) or account IDs. Used only with use_organizations = true. | `[]` |
| `enforce_for` | Resource types for which the tag policy BLOCKS tagging that breaks it, e.g. ["ec2:instance"]. [] reports only. | `[]` |
| `create_config_recorder` | Create an AWS Config recorder, S3 bucket and delivery channel. Leave false if Config is already on in this region (one recorder per region). | `false` |
| `recorded_resource_types` | Resource types the new recorder records (only with create_config_recorder = true). Fewer types cost less. | `["AWS::EC2::Instance", "AWS::EC2::Volume", "AWS::RDS::DBInstance", "AWS::S3::Bucket", "AWS::Lambda::Function", "AWS::ECS::Service", "AWS::EKS::Cluster", "AWS::DynamoDB::Table", "AWS::ElasticLoadBalancingV2::LoadBalancer"]` |
| `extra_tags` | More tags to add to everything this kit creates. | `{}` |

## Outputs
`tags`, `config_rule_name`, `tag_policy_id`, `tag_policy_json`.

## Before you destroy
- Destroy removes the rule and the tag policy; nothing is untagged.
- With `create_config_recorder = true` it also **turns AWS Config recording off** in this region. If other rules or Security Hub rely on it, `terraform state rm` the recorder, delivery channel, recorder status and bucket first.
- The Config bucket is not emptied: destroy stops at a non-empty bucket. Empty it by hand if you want it gone.

## Good to know
- Results: AWS Config → Rules → `config_rule_name` → Noncompliant resources. Organizations → Tag policies → Compliance report shows the policy's view (management account).
- Tag keys are case sensitive: `costcentre` does not satisfy `CostCentre`.

## Support
Open an issue on GitHub. Want Coverops engineers to apply it for you? See the setup service on marketplace.coverops.dev.
