# =============================================================================
# State Backend Module — Main Configuration
# =============================================================================
# Creates the infrastructure needed to store Terraform state remotely:
#
#   1. S3 Bucket — stores the actual state files
#      - Versioning: keeps history of every state change (rollback capability)
#      - Encryption: AES-256 server-side encryption at rest
#      - TLS-only: denies any unencrypted (HTTP) access
#      - Public access blocked: four-layer protection against accidental exposure
#      - prevent_destroy: safety net against accidental deletion
#
#   2. DynamoDB Table — legacy state locking table
#      - Note: With Terraform's `use_lockfile = true`, S3-native locking is
#        used instead of DynamoDB. This table is kept provisioned for legacy
#        compatibility but is not actively used for locking.
#      - PROVISIONED mode with minimal RCU/WCU to stay within free tier
#
# Why S3 for state?
#   S3 is the most common and recommended backend for AWS-based Terraform
#   projects. It's durable (99.999999999% / 11 nines), versioned, encrypted,
#   and integrates natively with IAM for access control.
# =============================================================================

# ---------------------------------------------------------------------------
# S3 Bucket — Terraform State Storage
# ---------------------------------------------------------------------------
resource "aws_s3_bucket" "terraform_state" {
  bucket = var.bucket_name

  # Prevent accidental deletion of this critical resource.
  # To actually destroy it, you must first remove this lifecycle block.
  lifecycle {
    prevent_destroy = true
  }

  tags = merge(var.tags, {
    Name = var.bucket_name
  })
}

# Enable versioning — every state change is preserved as a new version.
# This allows you to recover from bad applies by reverting to a previous state.
resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption — state files often contain sensitive data
# like resource IDs, connection strings, and configuration values.
resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Block ALL public access — state files should never be publicly accessible.
# This is a four-layer defense:
#   1. block_public_acls: prevents adding public ACLs
#   2. block_public_policy: prevents adding public bucket policies
#   3. ignore_public_acls: ignores any existing public ACLs
#   4. restrict_public_buckets: restricts public bucket policies
resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce TLS-only access — deny any requests made over plain HTTP.
# This ensures state data is always encrypted in transit.
resource "aws_s3_bucket_policy" "enforce_tls" {
  bucket = aws_s3_bucket.terraform_state.id

  # Wait for public access block to be applied first
  depends_on = [aws_s3_bucket_public_access_block.terraform_state]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLSOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.terraform_state.arn,
          "${aws_s3_bucket.terraform_state.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# ---------------------------------------------------------------------------
# DynamoDB Table — Legacy State Locking
# ---------------------------------------------------------------------------
# Note: With `use_lockfile = true` in the backend configuration, Terraform
# uses S3-native locking (via .tflock files) instead of DynamoDB. This table
# is still provisioned for backward compatibility but is not actively used.
#
# The table uses PROVISIONED billing mode with minimal capacity (2 RCU / 2 WCU)
# to stay within the AWS Free Tier.
resource "aws_dynamodb_table" "terraform_lock" {
  name         = var.dynamodb_table_name
  billing_mode = "PROVISIONED"

  # Minimal throughput — just enough for occasional lock operations
  read_capacity  = 2
  write_capacity = 2

  # The "LockID" attribute is required by Terraform's DynamoDB locking mechanism
  hash_key = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  # Prevent accidental deletion
  lifecycle {
    prevent_destroy = true
  }

  tags = merge(var.tags, {
    Name = var.dynamodb_table_name
  })
}
