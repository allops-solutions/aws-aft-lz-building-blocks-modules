# VPC Flow Logs Bucket

Creates a protected S3 bucket in the current AWS account for centralized VPC
Flow Logs delivery from every account in the current AWS Organization.

The module discovers the current account ID, AWS Region, and Organization ID.
It is independent of AFT and uses the caller's default AWS provider.

## Resources

- S3 bucket named `vpc-flow-logs-<account-id>-<region>-<random-suffix>`
- Stable six-character random suffix stored in Terraform state
- SSE-S3 (`AES256`) default encryption
- S3 Public Access Block with all four settings enabled
- Bucket Owner Enforced ownership controls
- Lifecycle expiration after the configured retention period
- Organization-scoped permissions for the VPC Flow Logs delivery service
- Bucket policy denying insecure HTTP transport
- Deletion protection through `force_destroy = false` and `prevent_destroy`

## Usage

```hcl
module "vpc_flow_logs_bucket" {
  source = "../../modules/log-archive/vpc-flow-logs-bucket"

  retention_days = 365
  tags           = local.tags
}
```

## Inputs

| Name | Description | Type | Default |
|---|---|---|---|
| `retention_days` | Number of days to retain VPC Flow Log objects before expiration. | `number` | n/a |
| `tags` | Tags to apply to the central VPC Flow Logs bucket. | `map(string)` | `{}` |

## Outputs

| Name | Description |
|---|---|
| `bucket_name` | Name of the central VPC Flow Logs S3 bucket. |
| `bucket_arn` | ARN of the central VPC Flow Logs S3 bucket. |

## Requirements

| Name | Version |
|---|---|
| Terraform | `>= 1.6.0` |
| AWS provider | `>= 6.23.0, < 7.0.0` |
| Random provider | `>= 3.0.0, < 4.0.0` |
