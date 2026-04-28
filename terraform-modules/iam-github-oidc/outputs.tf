# =============================================================================
# IAM GitHub OIDC Module — Outputs
# =============================================================================
# These outputs provide the ARNs and URLs needed to configure GitHub Actions
# secrets and verify the OIDC setup.
# =============================================================================

output "oidc_provider_arn" {
  description = "ARN of the GitHub OIDC identity provider in AWS."
  value       = aws_iam_openid_connect_provider.github.arn
}

output "oidc_provider_url" {
  description = "URL of the GitHub OIDC identity provider."
  value       = aws_iam_openid_connect_provider.github.url
}

output "plan_role_arn" {
  description = "ARN of the IAM role for GitHub Actions terraform plan (read-only)."
  value       = aws_iam_role.github_actions_plan.arn
}

output "plan_role_name" {
  description = "Name of the IAM role for GitHub Actions terraform plan."
  value       = aws_iam_role.github_actions_plan.name
}

output "apply_role_arn" {
  description = "ARN of the IAM role for GitHub Actions terraform apply (scoped write)."
  value       = aws_iam_role.github_actions_apply.arn
}

output "apply_role_name" {
  description = "Name of the IAM role for GitHub Actions terraform apply."
  value       = aws_iam_role.github_actions_apply.name
}
