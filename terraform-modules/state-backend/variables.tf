# =============================================================================
# State Backend Module — Variables
# =============================================================================
# These variables configure the S3 bucket and DynamoDB table used to store
# Terraform state remotely. Remote state is critical for:
#   - Team collaboration (shared state)
#   - State locking (prevent concurrent modifications)
#   - State versioning (rollback capability)
# =============================================================================

variable "bucket_name" {
  description = "Name of the S3 bucket for storing Terraform state files. Must be globally unique across all AWS accounts."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "Bucket name must be 3-63 characters, lowercase letters, numbers, hyphens, and periods only."
  }
}

variable "dynamodb_table_name" {
  description = "Name of the DynamoDB table for Terraform state locking. Note: With use_lockfile = true, S3-native locking is used instead, but this table is kept for legacy compatibility."
  type        = string
  default     = "terraform-state-lock"
}

variable "tags" {
  description = "Common tags to apply to all resources in this module."
  type        = map(string)
  default = {
    ManagedBy = "terraform"
    Module    = "state-backend"
  }
}
