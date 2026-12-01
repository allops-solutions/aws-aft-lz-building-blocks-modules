# ==============================================================================
# CI/CD Module — Variables
#
# This module supports two deployment types:
#   - "hub"   → deployed in the central CICD account (OIDC provider, service roles)
#   - "spoke" → deployed in workload accounts (cross-account deployment roles)
#
# Spoke roles are fully defined by the caller through custom_deployment_roles
# (including any admin deployer role). The module hardcodes no role.
# ==============================================================================

variable "deployment_type" {
  description = "Whether this module is deployed in the central CICD account ('hub') or a workload account ('spoke')."
  type        = string
  validation {
    condition     = contains(["hub", "spoke"], var.deployment_type)
    error_message = "deployment_type must be 'hub' or 'spoke'."
  }
}

# --- Hub-mode variables (CICD account) ---

variable "oidc_providers" {
  description = <<-EOT
    OIDC identity providers to register in the CICD account (hub mode only),
    keyed by a short name. Works for GitHub, GitLab.com and self-hosted GitLab.
    The issuer must be reachable from the public internet by AWS STS (AWS
    fetches the discovery document and JWKS from it).
    Example:
      oidc_providers = {
        github = { url = "https://token.actions.githubusercontent.com" }
        gitlab = { url = "https://gitlab.example.com", audience = "sts.amazonaws.com" }
      }
  EOT
  type = map(object({
    url      = string
    audience = optional(string, "sts.amazonaws.com")
  }))
  default = {}
  validation {
    condition     = alltrue([for p in values(var.oidc_providers) : can(regex("^https://[^/]+$", p.url))])
    error_message = "Each provider url must be an https URL without a trailing slash or path."
  }
}

variable "oidc_roles" {
  description = <<-EOT
    OIDC roles to create in the CICD account (hub mode only). Each role trusts
    one provider from oidc_providers, narrowed by subject_filter, and may only
    sts:AssumeRole the listed role names in workload accounts.
    subject_filter examples:
      GitHub: "repo:your-org/your-repo:ref:refs/heads/main"
      GitLab: "project_path:group/project:ref_type:branch:ref:main"
    Example:
      oidc_roles = {
        "gitlab-image-builder" = {
          provider             = "gitlab"
          subject_filter       = "project_path:my-group/my-app:ref_type:branch:ref:main"
          assumable_role_names = ["cicd-ecr-push"]
        }
      }
  EOT
  type = map(object({
    provider             = string
    subject_filter       = string
    assumable_role_names = list(string)
    policy_arns          = optional(list(string), [])
  }))
  default = {}
}

# --- Spoke-mode variables (workload accounts) ---

variable "cicd_account_id" {
  description = "AWS account ID of the central CICD account (spoke mode only). The deployment roles trust this account."
  type        = string
  default     = ""
}

variable "custom_deployment_roles" {
  description = <<-EOT
    Additional deployment roles with restricted permissions (spoke mode only).

    Example:
      custom_deployment_roles = {
        "app-deployer" = {
          policy_arns          = ["arn:aws:iam::aws:policy/AWSLambda_FullAccess"]
          inline_policy_json   = null
          # or tfvars-friendly statements (no data sources needed):
          # inline_policy_statements = [{ actions = ["ecr:GetAuthorizationToken"], resources = ["*"] }]
          permissions_boundary = null
        }
      }
  EOT
  type = map(object({
    policy_arns          = optional(list(string), [])
    inline_policy_json   = optional(string)
    permissions_boundary = optional(string)
    inline_policy_statements = optional(list(object({
      sid       = optional(string)
      effect    = optional(string, "Allow")
      actions   = list(string)
      resources = list(string)
    })), [])
  }))
  default = {}
}

# --- Common ---

variable "tags" {
  description = "Tags to apply to all resources. Passed in from the root module."
  type        = map(string)
}
