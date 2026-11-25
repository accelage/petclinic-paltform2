variable "project" {
  description = "Project name"
  type        = string
  default     = "petclinic"
}

variable "environment" {
  description = "Environment name (dev or prod)"
  type        = string

  validation {
    condition     = can(regex("^(dev|prod)$", var.environment))
    error_message = "Environment must be 'dev' or 'prod'."
  }
}

variable "service_names" {
  description = "List of microservice names for ECR repositories"
  type        = list(string)
}

variable "tag_mutability" {
  description = "Image tag mutability (MUTABLE for dev, IMMUTABLE for prod)"
  type        = string
  default     = "MUTABLE"

  validation {
    condition     = can(regex("^(MUTABLE|IMMUTABLE)$", var.tag_mutability))
    error_message = "Tag mutability must be MUTABLE or IMMUTABLE."
  }
}

variable "tags" {
  description = "Additional tags to apply to ECR repositories"
  type        = map(string)
  default     = {}
}
