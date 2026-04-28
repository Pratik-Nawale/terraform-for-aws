# =============================================================================
# State Backend Module — Outputs
# =============================================================================
# These outputs are used to configure the Terraform backend block and
# for reference in the root module.
# =============================================================================

output "bucket_name" {
  description = "Name of the S3 bucket storing Terraform state."
  value       = aws_s3_bucket.terraform_state.id
}

output "bucket_arn" {
  description = "ARN of the S3 bucket storing Terraform state."
  value       = aws_s3_bucket.terraform_state.arn
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table for legacy state locking."
  value       = aws_dynamodb_table.terraform_lock.name
}

output "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table for legacy state locking."
  value       = aws_dynamodb_table.terraform_lock.arn
}
