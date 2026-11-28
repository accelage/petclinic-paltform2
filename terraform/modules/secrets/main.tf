# Non-RDS Application Secrets in AWS Secrets Manager (PETPLAT-33)
resource "aws_secretsmanager_secret" "openai_api_key" {
  name                    = "petclinic/${var.environment}/openai-api-key"
  recovery_window_in_days = 0

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-openai-api-key"
    }
  )
}

resource "aws_secretsmanager_secret_version" "openai_api_key" {
  secret_id     = aws_secretsmanager_secret.openai_api_key.id
  secret_string = coalesce(var.openai_api_key, "demo-api-key-placeholder")
}

# ==============================================================================
# IRSA Role for External Secrets Operator (PETPLAT-37)
# ==============================================================================

data "aws_iam_policy_document" "eso_assume_role" {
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
      values   = ["system:serviceaccount:external-secrets:external-secrets-sa"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eso" {
  name = "petclinic-${var.environment}-eso-role"

  assume_role_policy = data.aws_iam_policy_document.eso_assume_role.json

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-eso-role"
    }
  )
}

resource "aws_iam_policy" "eso" {
  name        = "petclinic-${var.environment}-eso-secrets-policy"
  description = "Allow reading petclinic secrets from Secrets Manager"
  policy      = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = "arn:aws:secretsmanager:*:*:secret:petclinic/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "eso" {
  policy_arn = aws_iam_policy.eso.arn
  role       = aws_iam_role.eso.name
}
