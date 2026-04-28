# =============================================================================
# Terraform & Provider Versions
# =============================================================================
# This file pins the Terraform version and provider versions to ensure
# reproducible infrastructure deployments across all environments.
#
# Why pin versions?
#   - Prevents "it works on my machine" issues
#   - Avoids surprise breaking changes from provider updates
#   - Ensures CI/CD uses the same versions as local development
# =============================================================================

terraform {
  required_version = ">= 1.14.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # ===========================================================================
  # S3 Backend Configuration
  # ===========================================================================
  # IMPORTANT: Uncomment this block AFTER you've bootstrapped the state backend.
  #
  # Steps:
  #   1. First run `terraform apply` with this block commented out (local state)
  #   2. This creates the S3 bucket and DynamoDB table
  #   3. Uncomment this block and update the bucket name
  #   4. Run `terraform init -migrate-state` to move state from local to S3
  #
  # See README.md for detailed migration instructions.
  # ===========================================================================

  # backend "s3" {
  #   bucket         = "tf-state-demo-xxxxx"          # Your S3 bucket name
  #   key            = "terraform.tfstate"             # State file path in bucket
  #   region         = "us-east-1"                     # Bucket region
  #   use_lockfile   = true                            # S3-native locking (no DynamoDB needed)
  #   encrypt        = true                            # Encrypt state at rest
  # }
}

# ---------------------------------------------------------------------------
# AWS Provider Configuration
# ---------------------------------------------------------------------------
provider "aws" {
  region = var.aws_region

  # Default tags applied to ALL resources created by this provider.
  # Individual resource tags are merged with these.
  default_tags {
    tags = {
      Project   = "terraform-for-aws"
      ManagedBy = "terraform"
    }
  }
}
