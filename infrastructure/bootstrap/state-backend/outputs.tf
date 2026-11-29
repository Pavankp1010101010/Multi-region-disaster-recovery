output "state_bucket_name" {
  description = "Name of the S3 bucket created to hold Terraform remote state for every environment."
  value       = aws_s3_bucket.terraform_state.bucket
}

output "state_bucket_arn" {
  description = "ARN of the Terraform state bucket."
  value       = aws_s3_bucket.terraform_state.arn
}

output "state_bucket_kms_key_arn" {
  description = "ARN of the customer-managed KMS key encrypting the Terraform state bucket."
  value       = aws_kms_key.terraform_state.arn
}

output "aws_region" {
  description = "Region the state bucket was created in."
  value       = var.aws_region
}
