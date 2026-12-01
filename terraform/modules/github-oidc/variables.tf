# GitHub OIDC Module Variables

variable "project" {
  type        = string
  description = "Project name"
  default     = "petclinic"
}

variable "environment" {
  type        = string
  description = "Environment name (dev/prod)"
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "Environment must be either dev or prod."
  }
}

variable "github_org" {
  type        = string
  description = "GitHub username or organization owning the spring-petclinic-microservices repo"
}

variable "app_repo_name" {
  type        = string
  description = "Application repository name"
  default     = "spring-petclinic-microservices"
}
