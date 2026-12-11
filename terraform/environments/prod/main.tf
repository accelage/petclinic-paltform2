# Local variables
locals {
  common_tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

# Import VPC module
module "vpc" {
  source = "../../modules/vpc"

  project            = var.project
  environment        = var.environment
  aws_region         = var.aws_region
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones

  tags = {}
}

# Import EKS module
module "eks" {
  source = "../../modules/eks"

  project       = var.project
  environment   = var.environment
  aws_region    = var.aws_region
  vpc_id        = module.vpc.vpc_id
  subnet_ids    = module.vpc.subnet_ids
  cluster_sg_id = module.vpc.eks_cluster_sg_id
  node_sg_id    = module.vpc.eks_node_sg_id

  eks_cluster_version    = var.eks_cluster_version
  eks_node_instance_type = var.eks_node_instance_type
  eks_node_desired_size  = var.eks_node_desired_size
  eks_node_min_size      = var.eks_node_min_size
  eks_node_max_size      = var.eks_node_max_size

  tags = {}
}

# Import ECR module
module "ecr" {
  source = "../../modules/ecr"

  project        = var.project
  environment    = var.environment
  service_names  = var.service_names
  tag_mutability = "IMMUTABLE"

  tags = {}
}

# Import RDS module
module "rds" {
  source = "../../modules/rds"

  project                 = var.project
  environment             = var.environment
  subnet_ids              = module.vpc.subnet_ids
  security_group_id       = module.vpc.rds_sg_id
  instance_class          = var.db_instance_class
  allocated_storage       = var.db_allocated_storage
  backup_retention_period = 30
  skip_final_snapshot     = false
  deletion_protection     = false

  tags = {}
}

# Allow MySQL from EKS generated cluster/node security group
resource "aws_security_group_rule" "rds_ingress_eks_generated" {
  description              = "Allow MySQL access from EKS generated cluster and node security group"
  type                     = "ingress"
  from_port                = 3306
  to_port                  = 3306
  protocol                 = "tcp"
  security_group_id        = module.vpc.rds_sg_id
  source_security_group_id = module.eks.eks_generated_cluster_security_group_id
}

# Import DNS module
module "dns" {
  source = "../../modules/dns"

  project            = var.project
  environment        = var.environment
  domain_name        = var.domain_name
  create_dns_record  = true
  alb_dns_name       = var.alb_dns_name
  alb_hosted_zone_id = var.alb_hosted_zone_id

  tags = {}
}

# Import Secrets module
module "secrets" {
  source = "../../modules/secrets"

  project           = var.project
  environment       = var.environment
  openai_api_key    = var.openai_api_key
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url

  tags = {}
}

# Import Karpenter module
module "karpenter" {
  source = "../../modules/karpenter"

  project           = var.project
  environment       = var.environment
  cluster_name      = module.eks.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  node_role_arn     = module.eks.node_role_arn

  tags = {}
}

# AWS Budget Alert ($100 monthly, actual spend thresholds at 50%, 80%, 100%)
resource "aws_budgets_budget" "monthly" {
  name         = "petclinic-${var.environment}-monthly-budget"
  budget_type  = "COST"
  limit_amount = "100"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }
}
