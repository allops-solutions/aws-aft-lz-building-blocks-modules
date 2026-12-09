data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_ssm_parameters_by_path" "central_logging" {
  provider = aws.aft-management

  path            = "/org/logging/vpc-flow-logs/"
  recursive       = false
  with_decryption = false

  lifecycle {
    postcondition {
      condition = length([
        for index, name in self.names : name
        if name == "/org/logging/vpc-flow-logs/bucket-name" && trimspace(nonsensitive(self.values[index])) != ""
      ]) == 1
      error_message = "Central VPC Flow Logs bucket metadata is unavailable. Onboard the Log Archive account and complete its log-archive customization so /org/logging/vpc-flow-logs/bucket-name exists in the AFT management account."
    }
  }
}

data "aws_ssm_parameter" "governed_regions" {
  provider = aws.aft-management

  name            = "/org/config/governed-regions"
  with_decryption = false

  lifecycle {
    postcondition {
      condition     = length(compact(split(",", trimspace(self.insecure_value)))) > 0
      error_message = "Control Tower governed-region metadata is empty. Apply the Control Tower setup first so /org/config/governed-regions is populated in the AFT management account."
    }
  }
}

data "aws_ssm_document" "vpc_flow_logs" {
  for_each = local.governed_regions

  region           = each.key
  name             = "AWS-EnableVPCFlowLogs"
  document_version = "1"

  lifecycle {
    postcondition {
      condition     = self.document_type == "Automation"
      error_message = "AWS-EnableVPCFlowLogs version 1 must be an Automation document in every governed region."
    }
  }
}
