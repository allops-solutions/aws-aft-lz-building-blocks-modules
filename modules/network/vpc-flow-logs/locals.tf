locals {
  bucket_name = trimspace(nonsensitive(coalesce(one([
    for index, name in data.aws_ssm_parameters_by_path.central_logging.names :
    data.aws_ssm_parameters_by_path.central_logging.values[index]
    if name == "/org/logging/vpc-flow-logs/bucket-name"
  ]), "")))

  governed_regions = toset(compact([
    for region in split(",", trimspace(data.aws_ssm_parameter.governed_regions.insecure_value)) :
    trimspace(region)
  ]))

  bucket_arn = "arn:${data.aws_partition.current.partition}:s3:::${local.bucket_name}"
}
