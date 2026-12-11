# ==============================================================================
# Karpenter Controller IRSA Role & Policy
# ==============================================================================

data "aws_iam_policy_document" "karpenter_controller_assume_role" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    effect  = "Allow"

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:kube-system:karpenter"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "karpenter_controller" {
  name = "petclinic-${var.environment}-karpenter-role"

  assume_role_policy = data.aws_iam_policy_document.karpenter_controller_assume_role.json

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-karpenter-role"
    }
  )
}

# IAM Instance Profile for Karpenter-launched nodes
resource "aws_iam_instance_profile" "karpenter_node" {
  name = "petclinic-${var.environment}-karpenter-node-profile"
  role = split("/", var.node_role_arn)[1]

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-karpenter-node-profile"
    }
  )
}

data "aws_iam_policy_document" "karpenter_controller" {
  statement {
    sid    = "KarpenterControllerEC2"
    effect = "Allow"
    actions = [
      "ec2:CreateFleet",
      "ec2:CreateLaunchTemplate",
      "ec2:CreateTags",
      "ec2:DeleteLaunchTemplate",
      "ec2:DescribeAvailabilityZones",
      "ec2:DescribeImages",
      "ec2:DescribeInstanceTypeOfferings",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeInstances",
      "ec2:DescribeLaunchTemplates",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeSpotPriceHistory",
      "ec2:DescribeSubnets",
      "ec2:RunInstances",
      "ec2:TerminateInstances",
      "pricing:GetProducts"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "KarpenterControllerEKS"
    effect = "Allow"
    actions = [
      "eks:DescribeCluster"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "KarpenterControllerSQS"
    effect = "Allow"
    actions = [
      "sqs:DeleteMessage",
      "sqs:GetQueueAttributes",
      "sqs:GetQueueUrl",
      "sqs:ReceiveMessage"
    ]
    resources = [aws_sqs_queue.karpenter_interruption.arn]
  }

  statement {
    sid    = "KarpenterControllerPassRole"
    effect = "Allow"
    actions = [
      "iam:PassRole"
    ]
    resources = [var.node_role_arn]
  }

  statement {
    sid    = "KarpenterControllerIAMInstanceProfile"
    effect = "Allow"
    actions = [
      "iam:CreateInstanceProfile",
      "iam:GetInstanceProfile",
      "iam:TagInstanceProfile",
      "iam:AddRoleToInstanceProfile",
      "iam:RemoveRoleFromInstanceProfile",
      "iam:DeleteInstanceProfile"
    ]
    resources = ["*"]
  }

  statement {
    sid       = "KarpenterControllerSSM"
    effect    = "Allow"
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:*::parameter/aws/service/*"]
  }
}

resource "aws_iam_policy" "karpenter_controller" {
  name        = "petclinic-${var.environment}-karpenter-controller-policy"
  description = "IAM policy for Karpenter controller"
  policy      = data.aws_iam_policy_document.karpenter_controller.json
}

resource "aws_iam_role_policy_attachment" "karpenter_controller" {
  policy_arn = aws_iam_policy.karpenter_controller.arn
  role       = aws_iam_role.karpenter_controller.name
}

# ==============================================================================
# SQS Interruption Queue & EventBridge Rules
# ==============================================================================

resource "aws_sqs_queue" "karpenter_interruption" {
  name                       = "petclinic-${var.environment}-karpenter-interruption"
  message_retention_seconds  = 86400
  visibility_timeout_seconds = 1200 # 20 minutes

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-karpenter-interruption"
    }
  )
}

data "aws_iam_policy_document" "karpenter_sqs_policy" {
  statement {
    sid    = "EventBridgeQueueAccess"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com", "sqs.amazonaws.com"]
    }
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.karpenter_interruption.arn]
  }
}

resource "aws_sqs_queue_policy" "karpenter_interruption" {
  queue_url = aws_sqs_queue.karpenter_interruption.id
  policy    = data.aws_iam_policy_document.karpenter_sqs_policy.json
}

# EventBridge Rules
resource "aws_cloudwatch_event_rule" "spot_interruption" {
  name        = "petclinic-${var.environment}-karpenter-spot-interruption"
  description = "Karpenter Spot Instance Interruption Warning"
  event_pattern = jsonencode({
    source      = ["aws.ec2"]
    detail-type = ["EC2 Spot Instance Interruption Warning"]
  })
}

resource "aws_cloudwatch_event_target" "spot_interruption" {
  rule      = aws_cloudwatch_event_rule.spot_interruption.name
  target_id = "KarpenterInterruptionQueue"
  arn       = aws_sqs_queue.karpenter_interruption.arn
}

resource "aws_cloudwatch_event_rule" "rebalance_recommendation" {
  name        = "petclinic-${var.environment}-karpenter-rebalance"
  description = "Karpenter EC2 Instance Rebalance Recommendation"
  event_pattern = jsonencode({
    source      = ["aws.ec2"]
    detail-type = ["EC2 Instance Rebalance Recommendation"]
  })
}

resource "aws_cloudwatch_event_target" "rebalance_recommendation" {
  rule      = aws_cloudwatch_event_rule.rebalance_recommendation.name
  target_id = "KarpenterInterruptionQueue"
  arn       = aws_sqs_queue.karpenter_interruption.arn
}

resource "aws_cloudwatch_event_rule" "instance_state_change" {
  name        = "petclinic-${var.environment}-karpenter-state-change"
  description = "Karpenter EC2 Instance State-change Notification"
  event_pattern = jsonencode({
    source      = ["aws.ec2"]
    detail-type = ["EC2 Instance State-change Notification"]
  })
}

resource "aws_cloudwatch_event_target" "instance_state_change" {
  rule      = aws_cloudwatch_event_rule.instance_state_change.name
  target_id = "KarpenterInterruptionQueue"
  arn       = aws_sqs_queue.karpenter_interruption.arn
}

resource "aws_cloudwatch_event_rule" "scheduled_change" {
  name        = "petclinic-${var.environment}-karpenter-health-event"
  description = "Karpenter AWS Health Event"
  event_pattern = jsonencode({
    source      = ["aws.health"]
    detail-type = ["AWS Health Event"]
  })
}

resource "aws_cloudwatch_event_target" "scheduled_change" {
  rule      = aws_cloudwatch_event_rule.scheduled_change.name
  target_id = "KarpenterInterruptionQueue"
  arn       = aws_sqs_queue.karpenter_interruption.arn
}
