# cicd-base

A versatile module that handles both sides of cross-account CI/CD deployments.
Controlled by the `deployment_type` variable to determine what resources to create.

## Design principle — role ownership

Each pipeline is responsible for creating its own CodeBuild and CodePipeline
service roles. Sharing a single service role across multiple pipelines violates
least privilege: the shared role accumulates permissions as pipelines are added
and can never be correctly scoped to any individual pipeline's resources.

This module therefore does **not** create CodeBuild or CodePipeline service
roles. Those are created by the pipeline module itself (e.g.
`layered-terraform-pipeline`).

What this module does create are the cross-account deployment roles — the roles
that pipeline CodeBuild jobs assume in target accounts to run Terraform. These
are the only roles whose lifecycle crosses the boundary between the CI/CD
account and the workload accounts, and they are the only ones that belong here.

## Deployment Types

### Hub mode (`deployment_type = "hub"`)

Deployed in the central CICD account. Creates:

- One OIDC provider per entry in `oidc_providers` (GitHub, GitLab.com, self-hosted GitLab)
- One IAM role per entry in `oidc_roles`, trusting one provider and narrowed by `subject_filter`
- Each role gets `sts:AssumeRole` only on the role names in `assumable_role_names`
- Publishes the CI/CD account ID to SSM (`/org/core/accounts/cicd`)
- Publishes each OIDC role ARN to SSM

### Spoke mode (`deployment_type = "spoke"`)

Deployed in workload accounts. Creates:

- Every role in `custom_deployment_roles`, trusting the CICD account (no role is hardcoded; an admin deployer is just an entry with `AdministratorAccess`)
- Publishes role ARNs to SSM for discovery

## Usage — Hub (CICD account customization)

```hcl
module "cicd" {
  source = "../../modules/cicd/cicd-base"

  providers = {
    aws.aft-management = aws.aft-management
  }

  deployment_type = "hub"

  oidc_providers = {
    gitlab = { url = "https://gitlab.example.com" }
  }
  oidc_roles = {
    "gitlab-image-builder" = {
      provider             = "gitlab"
      subject_filter       = "project_path:group/project:ref_type:branch:ref:main"
      assumable_role_names = ["cicd-ecr-push"]
    }
  }

  tags = local.tags
}
```

## Usage — Spoke (workload account customization)

```hcl
module "cicd" {
  source = "../../modules/cicd/cicd-base"

  providers = {
    aws.aft-management = aws.aft-management
  }

  deployment_type = "spoke"
  cicd_account_id = data.aws_ssm_parameter.cicd_account_id.value

  custom_deployment_roles = {
    "app-deployer" = {
      policy_arns = ["arn:aws:iam::aws:policy/AWSLambda_FullAccess"]
    }
  }

  tags = local.tags
}
```

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| `deployment_type` | `"hub"` (CICD account) or `"spoke"` (workload account) | `string` | — |
| `oidc_providers` | Map of OIDC issuers: url, optional audience (hub only) | `map(object)` | `{}` |
| `oidc_roles` | Map of roles: provider, subject_filter, assumable_role_names, policy_arns (hub only) | `map(object)` | `{}` |
| `cicd_account_id` | CICD account ID to trust (spoke only) | `string` | `""` |
| `custom_deployment_roles` | Map of custom roles with policies (spoke only) | `map(object)` | `{}` |
| `tags` | Tags to apply to all resources | `map(string)` | — |

## Outputs

| Name | Description |
|------|-------------|
| `oidc_role_arns` | Map of OIDC role names to ARNs (hub) |
| `custom_role_arns` | Map of custom role names to ARNs (spoke) |

## SSM Parameters Published

| Path | Value | Mode |
|------|-------|------|
| `/org/core/accounts/cicd` | CI/CD account ID | hub |
| `/org/cicd/service-roles/oidc/<name>` | OIDC role ARN | hub |
| `/org/cicd/roles/<account_id>/custom/<name>` | Role ARN | spoke |
