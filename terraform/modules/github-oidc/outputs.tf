# GitHub OIDC Module Outputs

output "role_arn" {
  description = "IAM Role ARN for GitHub Actions OIDC federation"
  value       = aws_iam_role.github_actions.arn
}

output "provider_arn" {
  description = "IAM OIDC Provider ARN"
  value       = aws_iam_openid_connect_provider.github.arn
}
