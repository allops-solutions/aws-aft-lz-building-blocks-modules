resource "aws_config_config_rule" "vpc_flow_logs" {
  for_each = local.governed_regions

  region                      = each.value
  name                        = "vpc-flow-logs-enabled"
  description                 = "Requires VPC Flow Logs with the configured traffic type."
  input_parameters            = jsonencode({ trafficType = var.traffic_type })
  maximum_execution_frequency = "One_Hour"

  scope {
    compliance_resource_types = ["AWS::EC2::VPC"]
  }

  source {
    owner             = "AWS"
    source_identifier = "VPC_FLOW_LOGS_ENABLED"
  }

  tags = var.tags
}

resource "aws_config_remediation_configuration" "vpc_flow_logs" {
  for_each = local.governed_regions

  region                     = each.value
  config_rule_name           = aws_config_config_rule.vpc_flow_logs[each.key].name
  resource_type              = "AWS::EC2::VPC"
  automatic                  = true
  maximum_automatic_attempts = 5
  retry_attempt_seconds      = 50
  target_id                  = data.aws_ssm_document.vpc_flow_logs[each.key].name
  target_type                = "SSM_DOCUMENT"
  target_version             = "1"

  parameter {
    name           = "VPCIds"
    resource_value = "RESOURCE_ID"
  }

  parameter {
    name         = "LogDestinationType"
    static_value = "s3"
  }

  parameter {
    name         = "LogDestinationArn"
    static_value = local.bucket_arn
  }

  parameter {
    name         = "TrafficType"
    static_value = var.traffic_type
  }

  parameter {
    name         = "AutomationAssumeRole"
    static_value = aws_iam_role.remediation.arn
  }

  depends_on = [aws_iam_role_policy.remediation]
}
