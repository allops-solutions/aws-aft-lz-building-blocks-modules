# ==============================================================================
# CI/CD Module
#
# A versatile module that handles both sides of cross-account CI/CD:
#
#   deployment_type = "hub" (CICD account):
#     - OIDC providers (GitHub, GitLab, self-hosted GitLab) + scoped IAM roles
#       (when oidc_providers / oidc_roles are non-empty)
#     - Each pipeline module (e.g. layered-terraform-pipeline) is responsible
#       for creating its own CodeBuild and CodePipeline service roles.
#
#   deployment_type = "spoke" (workload accounts):
#     - Roles from custom_deployment_roles (any policies, including an admin
#       deployer role if the caller defines one) trusting the CICD account
#
# Both modes publish role ARNs to SSM in the AFT management account.
# ==============================================================================

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  is_hub   = var.deployment_type == "hub"
  is_spoke = var.deployment_type == "spoke"

  oidc_providers = local.is_hub ? var.oidc_providers : {}
  oidc_roles     = local.is_hub ? var.oidc_roles : {}
}

# ==============================================================================
# HUB MODE - OIDC Providers and Roles (GitHub, GitLab, self-hosted GitLab)
#
# One provider per issuer, many roles per provider. Each role is narrowed by
# the aud and sub conditions and can only sts:AssumeRole the spoke role names
# listed in assumable_role_names.
# ==============================================================================
resource "aws_iam_openid_connect_provider" "this" {
  for_each = local.oidc_providers

  url            = each.value.url
  client_id_list = [each.value.audience]

  # Empty: AWS validates the issuer TLS chain against its trusted root CAs.
  thumbprint_list = []

  tags = var.tags
}

data "aws_iam_policy_document" "oidc_trust" {
  for_each = local.oidc_roles

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.this[each.value.provider].arn]
    }

    # IAM condition keys use the issuer host without the https:// prefix
    condition {
      test     = "StringEquals"
      variable = "${trimprefix(local.oidc_providers[each.value.provider].url, "https://")}:aud"
      values   = [local.oidc_providers[each.value.provider].audience]
    }

    condition {
      test     = "StringLike"
      variable = "${trimprefix(local.oidc_providers[each.value.provider].url, "https://")}:sub"
      values   = [each.value.subject_filter]
    }
  }
}

resource "aws_iam_role" "oidc" {
  for_each = local.oidc_roles

  name               = each.key
  assume_role_policy = data.aws_iam_policy_document.oidc_trust[each.key].json
  tags               = var.tags

  lifecycle {
    precondition {
      condition     = contains(keys(local.oidc_providers), each.value.provider)
      error_message = "oidc_roles[\"${each.key}\"].provider \"${each.value.provider}\" is not defined in oidc_providers."
    }
  }
}

data "aws_iam_policy_document" "oidc_assume_workloads" {
  for_each = local.oidc_roles

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    resources = [
      for name in each.value.assumable_role_names : "arn:aws:iam::*:role/${name}"
    ]
  }
}

resource "aws_iam_role_policy" "oidc_assume_workloads" {
  for_each = local.oidc_roles

  name   = "assume-workload-deployment-roles"
  role   = aws_iam_role.oidc[each.key].name
  policy = data.aws_iam_policy_document.oidc_assume_workloads[each.key].json
}

resource "aws_iam_role_policy_attachment" "oidc_extra" {
  for_each = {
    for pair in flatten([
      for role_name, role_config in local.oidc_roles : [
        for idx, policy_arn in role_config.policy_arns : {
          key        = "${role_name}-${idx}"
          role_name  = role_name
          policy_arn = policy_arn
        }
      ]
    ]) : pair.key => pair
  }

  role       = aws_iam_role.oidc[each.value.role_name].name
  policy_arn = each.value.policy_arn
}

# ==============================================================================
# SPOKE MODE — Trust Policy
# ==============================================================================

data "aws_iam_policy_document" "trust_cicd_account" {
  count = local.is_spoke ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.cicd_account_id}:root"]
    }
  }
}

# ==============================================================================
# SPOKE MODE — Custom Deployment Roles
# ==============================================================================

resource "aws_iam_role" "custom" {
  for_each = local.is_spoke ? var.custom_deployment_roles : {}

  name                 = each.key
  assume_role_policy   = data.aws_iam_policy_document.trust_cicd_account[0].json
  permissions_boundary = each.value.permissions_boundary
  tags                 = var.tags
}

resource "aws_iam_role_policy_attachment" "custom" {
  for_each = {
    for pair in flatten([
      for role_name, role_config in (local.is_spoke ? var.custom_deployment_roles : {}) : [
        for idx, policy_arn in role_config.policy_arns : {
          key        = "${role_name}-${idx}"
          role_name  = role_name
          policy_arn = policy_arn
        }
      ]
    ]) : pair.key => pair
  }

  role       = aws_iam_role.custom[each.value.role_name].name
  policy_arn = each.value.policy_arn
}

data "aws_iam_policy_document" "custom_inline" {
  for_each = {
    for name, config in (local.is_spoke ? var.custom_deployment_roles : {}) :
    name => config if config.inline_policy_json != null || length(config.inline_policy_statements) > 0
  }

  source_policy_documents = each.value.inline_policy_json != null ? [each.value.inline_policy_json] : []

  dynamic "statement" {
    for_each = each.value.inline_policy_statements
    content {
      sid       = statement.value.sid
      effect    = statement.value.effect
      actions   = statement.value.actions
      resources = statement.value.resources
    }
  }
}

resource "aws_iam_role_policy" "custom_inline" {
  for_each = data.aws_iam_policy_document.custom_inline

  name   = "${each.key}-inline"
  role   = aws_iam_role.custom[each.key].name
  policy = each.value.json
}
