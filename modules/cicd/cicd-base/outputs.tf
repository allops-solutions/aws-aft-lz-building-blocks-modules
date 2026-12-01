# ==============================================================================
# CI/CD Module — Outputs
# ==============================================================================

# --- Hub mode outputs ---

output "oidc_role_arns" {
  description = "Map of OIDC role names to their ARNs (hub mode only)."
  value       = { for name, role in aws_iam_role.oidc : name => role.arn }
}

# --- Spoke mode outputs ---

output "custom_role_arns" {
  description = "Map of custom deployment role names to their ARNs (spoke mode only)."
  value       = { for name, role in aws_iam_role.custom : name => role.arn }
}
