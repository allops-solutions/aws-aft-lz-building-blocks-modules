output "bucket_name" {
  description = "Name of the central VPC Flow Logs S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN of the central VPC Flow Logs S3 bucket."
  value       = aws_s3_bucket.this.arn
}
