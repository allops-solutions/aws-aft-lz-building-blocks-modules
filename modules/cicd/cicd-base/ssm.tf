# ==============================================================================
# SSM Parameters — Role Discovery
#
# Both hub and spoke modes publish role ARNs to the AFT management account
# so that roles can be discovered across accounts without hardcoding.
# ==============================================================================

# --- Hub mode: publish account ID ---

resource "aws_ssm_parameter" "hub_account_id" {
  count = local.is_hub ? 1 : 0

  provider    = aws.aft-management
  name        = "/org/core/accounts/cicd"
  type        = "String"
  description = "Central CI/CD account ID"
  value       = data.aws_caller_identity.current.account_id
  tags        = var.tags
}

resource "aws_ssm_parameter" "oidc_roles" {
  for_each = local.oidc_roles

  provider    = aws.aft-management
  name        = "/org/cicd/service-roles/oidc/${each.key}"
  type        = "String"
  description = "OIDC role '${each.key}' (provider ${each.value.provider}) ARN in CICD account"
  value       = aws_iam_role.oidc[each.key].arn
  tags        = var.tags
}

# --- Spoke mode: publish deployment role ARNs ---

resource "aws_ssm_parameter" "custom_roles" {
  for_each = local.is_spoke ? var.custom_deployment_roles : {}

  provider    = aws.aft-management
  name        = "/org/cicd/roles/${data.aws_caller_identity.current.account_id}/custom/${each.key}"
  type        = "String"
  description = "Custom CI/CD role '${each.key}' ARN for account ${data.aws_caller_identity.current.account_id}"
  value       = aws_iam_role.custom[each.key].arn
  tags        = var.tags
}
