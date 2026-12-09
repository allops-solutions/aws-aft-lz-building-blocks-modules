data "aws_iam_policy_document" "remediation_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ssm.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${data.aws_partition.current.partition}:ssm:*:${data.aws_caller_identity.current.account_id}:automation-execution/*"]
    }
  }
}

data "aws_iam_policy_document" "remediation" {
  statement {
    sid     = "CreateVpcFlowLogs"
    effect  = "Allow"
    actions = ["ec2:CreateFlowLogs"]

    resources = flatten([
      for region in local.governed_regions : [
        "arn:${data.aws_partition.current.partition}:ec2:${region}:${data.aws_caller_identity.current.account_id}:vpc/*",
        "arn:${data.aws_partition.current.partition}:ec2:${region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*",
      ]
    ])
  }

  statement {
    sid    = "ManageFlowLogDelivery"
    effect = "Allow"
    actions = [
      "logs:CreateLogDelivery",
      "logs:DeleteLogDelivery",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role" "remediation" {
  name               = "vpc-flow-logs-remediation"
  description        = "Allows Systems Manager to enable VPC Flow Logs for AWS Config remediation"
  assume_role_policy = data.aws_iam_policy_document.remediation_assume_role.json

  tags = var.tags
}

resource "aws_iam_role_policy" "remediation" {
  name   = "vpc-flow-logs-remediation"
  role   = aws_iam_role.remediation.id
  policy = data.aws_iam_policy_document.remediation.json
}
