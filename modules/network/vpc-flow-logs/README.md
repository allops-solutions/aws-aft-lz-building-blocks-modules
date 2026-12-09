# VPC Flow Logs Enforcement

Creates regional AWS Config rules and automatic Systems Manager remediations
that enable VPC Flow Logs for member-account VPCs and deliver them to the
central Log Archive bucket.

The module discovers both the complete Control Tower governed-region list and
the central bucket name from the AFT management account. It creates one Config
rule and remediation per governed region and one shared remediation IAM role
in the target member account.

## Prerequisites

- The Control Tower setup has published `/org/config/governed-regions`.
- The Log Archive account customization has published
  `/org/logging/vpc-flow-logs/bucket-name`.
- Control Tower-managed AWS Config recorders and delivery channels are active
  in every governed region.
- The AFT execution role can read `AWS-EnableVPCFlowLogs` with
  `ssm:GetDocument`, create the Config and IAM resources, and pass the
  remediation role to Systems Manager when calling
  `config:PutRemediationConfigurations`. Scope `iam:PassRole` to the
  remediation role and restrict it with `iam:PassedToService =
  ssm.amazonaws.com` where possible.
- The existing cross-account AFT management provider role can call
  `ssm:GetParametersByPath` for the central logging path and `ssm:GetParameter`
  for `/org/config/governed-regions`.
- The existing AWS Config role or service-linked role remains healthy. This
  module does not create or modify Config service roles.

## Usage

Future account customizations can enable the module with caller-level `count`:

```hcl
module "vpc_flow_logs" {
  count  = local.building_blocks.vpc_flow_logs ? 1 : 0
  source = "../../modules/network/vpc-flow-logs"

  providers = {
    aws                = aws
    aws.aft-management = aws.aft-management
  }

  tags = local.tags
}
```

When `count = 0`, Terraform creates no module instance, resources, or shared
SSM lookups.

## Behavior and limitations

- The `VPC_FLOW_LOGS_ENABLED` managed rule checks Flow Logs existence and
  traffic type, but does not enforce the exact destination.
- Existing compliant Flow Logs are not intentionally deleted or replaced.
- Automatic remediation can act on stale AWS Config compliance data.
- `AWS-EnableVPCFlowLogs` does not perform its own existing-flow-log lookup.
- An Automation can report success even when individual VPC operations fail.
  Inspect its `SuccessfulVPCs` and `FailedVPCs` outputs during testing.
- Disabling the module removes its Config rules, remediation configurations,
  and IAM resources. It does not remove Flow Logs previously created by SSM.
- Validate actual cross-account and cross-region S3 delivery end to end.
- Existing Security Hub `REJECT` rules remain untouched.
- SCP protection is outside this module and remains future work.

## Governed-region changes

Adding a region requires only updating the Control Tower `governed_regions`
configuration, applying it so the shared parameter is refreshed, and rerunning
the relevant account customizations.

To remove a region safely:

1. Remove it from the existing Control Tower `governed_regions` value, but first
   run a reviewed, targeted plan and apply for only
   `aws_ssm_parameter.governed_regions`. This publishes the reduced discovery
   list without changing Control Tower or region-deny controls yet.
2. Rerun every account customization that uses this module and confirm its
   Config rule and remediation have been removed from that region.
3. Run and approve the complete Control Tower setup plan to withdraw governance
   and update region-deny controls.

Do not use routine Terraform targeting for deployment; this is an exceptional
ordering step for governed-region removal.

## Inputs

| Name | Description | Type | Default |
|---|---|---|---|
| `tags` | Tags for taggable enforcement resources. | `map(string)` | `{}` |
| `traffic_type` | Required and remediated traffic type. | `string` | `ALL` |

## Requirements

| Name | Version |
|---|---|
| Terraform | `>= 1.6.0` (AFT uses `1.9.8`) |
| AWS provider | `>= 6.23.0, < 7.0.0` |
