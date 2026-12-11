# AWS Account ID (used for S3 bucket name and ECR registry)
variable "aws_account_id" {
  description = "AWS Account ID for resource naming"
  type        = string
}

# AWS Region
variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "eu-north-1"
}

# Project name
variable "project" {
  description = "Project name"
  type        = string
  default     = "petclinic"
}

# Environment name
variable "environment" {
  description = "Environment name (dev or prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = can(regex("^(dev|prod)$", var.environment))
    error_message = "Environment must be 'dev' or 'prod'."
  }
}

# VPC Configuration
variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones for subnets"
  type        = list(string)
  default     = ["eu-north-1a", "eu-north-1b"]
}

# EKS Configuration
variable "eks_cluster_version" {
  description = "Kubernetes version for EKS cluster"
  type        = string
  default     = "1.35"
}

variable "eks_node_instance_type" {
  description = "EC2 instance type for EKS nodes"
  type        = string
  default     = "t4g.small"
}

variable "eks_node_desired_size" {
  description = "Desired number of nodes in EKS node group"
  type        = number
  default     = 8
}

variable "eks_node_min_size" {
  description = "Minimum number of nodes in EKS node group"
  type        = number
  default     = 2
}

variable "eks_node_max_size" {
  description = "Maximum number of nodes in EKS node group"
  type        = number
  default     = 4
}

# Service names for ECR repositories
variable "service_names" {
  description = "List of service names for ECR repositories"
  type        = list(string)
  default = [
    "config-server",
    "discovery-server",
    "api-gateway",
    "customers-service",
    "visits-service",
    "vets-service",
    "genai-service",
    "admin-server"
  ]
}

# RDS Configuration
variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "Allocated storage for RDS in GB"
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Name of the database"
  type        = string
  default     = "petclinic"
}

# DNS Configuration (optional)
variable "domain_name" {
  description = "Domain name for Route 53"
  type        = string
  default     = ""
}

variable "zone_id" {
  description = "Route 53 hosted zone ID"
  type        = string
  default     = ""
}

variable "alb_dns_name" {
  description = "ALB DNS name for Route 53 alias record"
  type        = string
  default     = ""
}

variable "alb_hosted_zone_id" {
  description = "ALB hosted zone ID for Route 53 alias record"
  type        = string
  default     = ""
}

# Secrets (sensitive)
variable "openai_api_key" {
  description = "OpenAI API key for genai-service"
  type        = string
  sensitive   = true
  default     = ""
}

variable "db_master_password" {
  description = "RDS master password"
  type        = string
  sensitive   = true
  default     = ""
}

variable "create_dns_record" {
  type    = bool
  default = false
}

variable "budget_alert_email" {
  description = "Email address for AWS Budget alerts"
  type        = string
  default     = "dasilva.bankole@gmail.com"
}