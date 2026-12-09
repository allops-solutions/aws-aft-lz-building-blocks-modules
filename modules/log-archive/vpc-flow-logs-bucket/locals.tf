locals {
  bucket_name = join("-", [
    "vpc-flow-logs",
    data.aws_caller_identity.current.account_id,
    data.aws_region.current.region,
    random_id.bucket_suffix.hex,
  ])
}
