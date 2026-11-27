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

variable "domain_name" {
  description = "Domain name for Route 53 hosted zone"
  type        = string
}

variable "create_dns_record" {
  description = "Whether to create Route 53 alias record pointing to ALB (requires ALB to exist)"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Additional tags to apply to DNS resources"
  type        = map(string)
  default     = {}
}
