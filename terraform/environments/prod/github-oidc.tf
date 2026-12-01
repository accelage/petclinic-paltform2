# GitHub OIDC Module Integration for Production

variable "github_org" {
  description = "GitHub username or organization for OIDC trust policy"
  type        = string
  default     = "accelage"
}

module "github_oidc" {
  source = "../../modules/github-oidc"

  project       = var.project
  environment   = var.environment
  github_org    = var.github_org
  app_repo_name = "spring-petclinic-microservices"
}

output "github_actions_role_arn" {
  description = "IAM Role ARN for GitHub Actions OIDC federation"
  value       = module.github_oidc.role_arn
}
