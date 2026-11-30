output "bucket_name" {
  value = aws_s3_bucket.this.bucket
}

output "bucket_arn" {
  value = aws_s3_bucket.this.arn
}

output "kms_key_arn" {
  value = aws_kms_key.this.arn
}

output "app_access_role_arn" {
  description = "IRSA role ARN to annotate the application's service account with, if create_app_access_role is true."
  value       = var.create_app_access_role ? aws_iam_role.app_access[0].arn : null
}
