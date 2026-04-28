# =============================================================================
# Root Module — Main Configuration
# =============================================================================
# This is the entry point for all infrastructure. It calls the reusable
# modules and defines any environment-specific resources.
#
# Architecture:
#   ├── state-backend module  → S3 bucket + DynamoDB table
#   ├── iam-github-oidc module → OIDC provider + Plan/Apply IAM roles
#   └── Demo EC2 instance      → Example infrastructure resource
# =============================================================================

# ---------------------------------------------------------------------------
# Module: State Backend (S3 + DynamoDB)
# ---------------------------------------------------------------------------
# Creates the S3 bucket for remote state storage and DynamoDB table for
# legacy state locking. This must be created FIRST before enabling the
# S3 backend in versions.tf.
module "state_backend" {
  source = "../terraform-modules/state-backend"

  bucket_name         = var.state_bucket_name
  dynamodb_table_name = "terraform-state-lock"

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
    Module      = "state-backend"
  }
}

# ---------------------------------------------------------------------------
# Module: IAM GitHub OIDC (Authentication + Authorization)
# ---------------------------------------------------------------------------
# Sets up OIDC federation so GitHub Actions can authenticate with AWS
# without long-lived access keys. Creates two IAM roles:
#   - Plan role: read-only (used in PR checks)
#   - Apply role: scoped write (used in manual deployments)
module "iam_github_oidc" {
  source = "../terraform-modules/iam-github-oidc"

  github_repo        = var.github_repo
  state_bucket_arn   = module.state_backend.bucket_arn
  state_bucket_name  = module.state_backend.bucket_name
  dynamodb_table_arn = module.state_backend.dynamodb_table_arn

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
    Module      = "iam-github-oidc"
  }
}

# ---------------------------------------------------------------------------
# Demo EC2 Instance — Example Infrastructure
# ---------------------------------------------------------------------------
# This is a simple EC2 instance to demonstrate how to add your own
# infrastructure resources. It uses:
#   - Amazon Linux 2023 AMI (latest, looked up via SSM parameter)
#   - t2.micro instance type (Free Tier eligible)
#   - Name tag for easy identification in the AWS Console
#
# To add your own resources, follow this pattern:
#   1. Define variables in variables.tf
#   2. Add the resource here
#   3. Add outputs in outputs.tf
#   4. Run `terraform plan` to preview changes
#   5. Run `terraform apply` to create the resource

# Look up the latest Amazon Linux 2023 AMI using SSM Parameter Store.
# This is the recommended way to find AMIs — it always returns the latest
# version without hardcoding AMI IDs (which are region-specific and change).
data "aws_ssm_parameter" "amazon_linux_2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_instance" "demo" {
  ami           = data.aws_ssm_parameter.amazon_linux_2023.value
  instance_type = var.demo_instance_type

  tags = {
    Name        = "terraform-demo-instance"
    Environment = var.environment
    Purpose     = "demo"
  }
}
