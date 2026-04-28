# =============================================================================
# Root Module — Variables
# =============================================================================
# All configurable values for the infrastructure. Sensitive defaults are NOT
# hardcoded — use terraform.tfvars or environment variables to set them.
#
# Variable precedence (highest to lowest):
#   1. -var flag on command line
#   2. TF_VAR_* environment variables
#   3. terraform.tfvars / *.auto.tfvars files
#   4. Default values defined here
# =============================================================================

variable "aws_region" {
  description = "AWS region where all resources will be created."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]{1}$", var.aws_region))
    error_message = "Must be a valid AWS region (e.g., us-east-1, eu-west-1)."
  }
}

variable "state_bucket_name" {
  description = "Globally unique name for the S3 bucket that stores Terraform state. Must be unique across ALL AWS accounts."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.state_bucket_name))
    error_message = "Bucket name must be 3-63 characters, lowercase letters, numbers, hyphens, and periods only."
  }
}

variable "github_repo" {
  description = "GitHub repository in 'owner/repo' format. Used in IAM trust policies for OIDC authentication."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+$", var.github_repo))
    error_message = "Must be in 'owner/repo' format (e.g., 'your-username/terraform-for-aws')."
  }
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, production). Used for resource tagging."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "Environment must be one of: dev, staging, production."
  }
}

variable "demo_instance_type" {
  description = "EC2 instance type for the demo instance. t2.micro is eligible for the AWS Free Tier."
  type        = string
  default     = "t2.micro"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*\\.[a-z0-9]+$", var.demo_instance_type))
    error_message = "Must be a valid EC2 instance type (e.g., t2.micro, t3.small)."
  }
}
