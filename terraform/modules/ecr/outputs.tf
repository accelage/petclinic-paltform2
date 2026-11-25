output "repository_urls" {
  description = "Map of service name to ECR repository URL"
  value       = { for k, repo in aws_ecr_repository.repos : k => repo.repository_url }
}

output "repository_arns" {
  description = "Map of service name to ECR repository ARN"
  value       = { for k, repo in aws_ecr_repository.repos : k => repo.arn }
}

output "environment" {
  description = "Environment name"
  value       = var.environment
}

output "image_tag_mutability" {
  description = "Image tag mutability setting"
  value       = var.tag_mutability
}
