# =============================================================================
# Root Module — Outputs
# =============================================================================
# Outputs are values that Terraform displays after `terraform apply`.
# They serve two purposes:
#   1. Quick reference — see important values without logging into AWS Console
#   2. Automation — other tools/scripts can use `terraform output -json`
# =============================================================================

# ---------------------------------------------------------------------------
# State Backend Outputs
# ---------------------------------------------------------------------------
output "state_bucket_name" {
  description = "Name of the S3 bucket storing Terraform state."
  value       = module.state_backend.bucket_name
}

output "state_bucket_arn" {
  description = "ARN of the S3 bucket storing Terraform state."
  value       = module.state_backend.bucket_arn
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table for legacy state locking."
  value       = module.state_backend.dynamodb_table_name
}

# ---------------------------------------------------------------------------
# IAM / OIDC Outputs
# ---------------------------------------------------------------------------
output "oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider in AWS."
  value       = module.iam_github_oidc.oidc_provider_arn
}

output "plan_role_arn" {
  description = "ARN of the Plan IAM role — add this as GitHub secret AWS_PLAN_ROLE_ARN."
  value       = module.iam_github_oidc.plan_role_arn
}

output "apply_role_arn" {
  description = "ARN of the Apply IAM role — add this as GitHub secret AWS_APPLY_ROLE_ARN."
  value       = module.iam_github_oidc.apply_role_arn
}

# ---------------------------------------------------------------------------
# Demo Instance Outputs
# ---------------------------------------------------------------------------
output "demo_instance_id" {
  description = "Instance ID of the demo EC2 instance."
  value       = aws_instance.demo.id
}

output "demo_instance_public_ip" {
  description = "Public IP address of the demo EC2 instance (if assigned)."
  value       = aws_instance.demo.public_ip
}

# ---------------------------------------------------------------------------
# GitHub Configuration Helper
# ---------------------------------------------------------------------------
# These outputs tell you exactly what to configure in your GitHub repository.
# After `terraform apply`, copy these values to the appropriate places.
output "github_secrets" {
  description = "Values to add as GitHub repository SECRETS (Settings → Secrets and variables → Actions → Secrets)."
  value = {
    AWS_PLAN_ROLE_ARN  = module.iam_github_oidc.plan_role_arn
    AWS_APPLY_ROLE_ARN = module.iam_github_oidc.apply_role_arn
  }
}

output "github_variables" {
  description = "Values to add as GitHub repository VARIABLES (Settings → Secrets and variables → Actions → Variables)."
  value = {
    TF_VAR_github_repo       = var.github_repo
    TF_VAR_state_bucket_name = var.state_bucket_name
  }
}

output "backend_config" {
  description = "Values to use when uncommenting the S3 backend block in versions.tf."
  value = {
    bucket       = module.state_backend.bucket_name
    key          = "terraform.tfstate"
    region       = var.aws_region
    use_lockfile = true
    encrypt      = true
  }
}
