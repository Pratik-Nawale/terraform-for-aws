# =============================================================================
# IAM GitHub OIDC Module — Variables
# =============================================================================
# These variables configure OpenID Connect (OIDC) federation between GitHub
# Actions and AWS, plus the IAM roles that GitHub Actions will assume.
#
# OIDC eliminates the need for long-lived AWS access keys stored as GitHub
# secrets. Instead, GitHub Actions requests short-lived credentials on each
# workflow run using a cryptographic token exchange.
# =============================================================================

variable "github_repo" {
  description = "GitHub repository in 'owner/repo' format (e.g., 'your-username/terraform-for-aws'). Used in IAM trust policies to restrict which repo can assume the roles."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+$", var.github_repo))
    error_message = "Must be in 'owner/repo' format (e.g., 'your-username/terraform-for-aws')."
  }
}

variable "state_bucket_arn" {
  description = "ARN of the S3 bucket used for Terraform state. The IAM roles need access to this bucket."
  type        = string
}

variable "state_bucket_name" {
  description = "Name of the S3 bucket used for Terraform state."
  type        = string
}

variable "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table used for legacy state locking."
  type        = string
}

variable "tags" {
  description = "Common tags to apply to all resources in this module."
  type        = map(string)
  default = {
    ManagedBy = "terraform"
    Module    = "iam-github-oidc"
  }
}
